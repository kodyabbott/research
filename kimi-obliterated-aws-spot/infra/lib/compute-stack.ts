import * as cdk from 'aws-cdk-lib';
import * as autoscaling from 'aws-cdk-lib/aws-autoscaling';
import * as ec2 from 'aws-cdk-lib/aws-ec2';
import * as iam from 'aws-cdk-lib/aws-iam';
import * as s3 from 'aws-cdk-lib/aws-s3';
import { Construct } from 'constructs';

export interface ComputeStackProps extends cdk.StackProps {
  az: string;
  sshCidr: string;
  publicKey: string;
  desired: number;
  bucket: s3.IBucket;
  volumeId: string;
}

// AWS Deep Learning Base OSS Nvidia Driver GPU AMI (Ubuntu 24.04) 20261218,
// which lists P6-B300 as supported. Pinned so a redeploy cannot change it.
const AMI_US_EAST_1 = 'ami-0f3444b701cb8ef7c';
const INSTANCE_TYPE = 'p6-b300.48xlarge'; // 8x B300, 192 vCPUs, 8x 3.8 TB instance-store NVMe

export class ComputeStack extends cdk.Stack {
  constructor(scope: Construct, id: string, props: ComputeStackProps) {
    super(scope, id, props);

    // One public subnet in one zone, no NAT. S3 traffic uses a gateway endpoint.
    const vpc = new ec2.Vpc(this, 'Vpc', {
      ipAddresses: ec2.IpAddresses.cidr('10.42.0.0/16'),
      availabilityZones: [props.az],
      natGateways: 0,
      subnetConfiguration: [{ name: 'public', subnetType: ec2.SubnetType.PUBLIC, cidrMask: 24 }],
      gatewayEndpoints: { s3: { service: ec2.GatewayVpcEndpointAwsService.S3 } },
    });

    // The model server binds to 127.0.0.1 on the node and is reached through an
    // SSH tunnel, so SSH from one address is the only inbound rule.
    const sg = new ec2.SecurityGroup(this, 'Ssh', {
      vpc,
      description: 'SSH from one address only',
      allowAllOutbound: true,
    });
    sg.addIngressRule(ec2.Peer.ipv4(props.sshCidr), ec2.Port.tcp(22), 'SSH from the operator');

    // Node role: the weights prefix read-write, the boot prefix read-only (so
    // code running on the node cannot change what the next node runs at boot),
    // and attach/detach for the one weights volume.
    const role = new iam.Role(this, 'NodeRole', {
      assumedBy: new iam.ServicePrincipal('ec2.amazonaws.com'),
      description: 'Kimi spot node: one bucket and one volume, nothing else',
    });
    props.bucket.grantReadWrite(role, 'weights/*');
    props.bucket.grantRead(role, 'boot/*');
    role.addToPolicy(new iam.PolicyStatement({
      actions: ['ec2:AttachVolume', 'ec2:DetachVolume'],
      resources: [`arn:aws:ec2:${this.region}:${this.account}:volume/${props.volumeId}`],
    }));
    role.addToPolicy(new iam.PolicyStatement({
      actions: ['ec2:AttachVolume', 'ec2:DetachVolume'],
      resources: [`arn:aws:ec2:${this.region}:${this.account}:instance/*`],
      conditions: { StringEquals: { 'aws:ResourceTag/Project': 'kimi-spot' } },
    }));
    role.addToPolicy(new iam.PolicyStatement({
      actions: ['ec2:DescribeVolumes'],
      resources: ['*'],
    }));

    const keyPair = new ec2.KeyPair(this, 'Key', {
      keyPairName: 'kimi-spot',
      publicKeyMaterial: props.publicKey,
    });

    // At boot the node runs boot/bootstrap.sh from the bucket if one is there.
    // With no script in the bucket the node comes up idle and is driven by hand.
    const userData = ec2.UserData.forLinux();
    userData.addCommands(
      'mkdir -p /opt/kimi',
      `printf 'BUCKET=%s\\nVOLUME_ID=%s\\nAWS_DEFAULT_REGION=%s\\n' '${props.bucket.bucketName}' '${props.volumeId}' '${this.region}' > /opt/kimi/env`,
      `if aws s3 cp "s3://${props.bucket.bucketName}/boot/bootstrap.sh" /opt/kimi/bootstrap.sh --region ${this.region}; then`,
      '  bash /opt/kimi/bootstrap.sh >> /var/log/kimi-boot.log 2>&1',
      'else',
      '  echo "no boot script in the bucket; waiting for the operator" >> /var/log/kimi-boot.log',
      'fi',
    );

    const launchTemplate = new ec2.LaunchTemplate(this, 'Node', {
      machineImage: ec2.MachineImage.genericLinux({ 'us-east-1': AMI_US_EAST_1 }),
      instanceType: new ec2.InstanceType(INSTANCE_TYPE),
      role,
      securityGroup: sg,
      keyPair,
      userData,
      requireImdsv2: true,
      httpPutResponseHopLimit: 1, // containers on the Docker bridge cannot reach instance credentials
      blockDevices: [{
        deviceName: '/dev/sda1',
        volume: ec2.BlockDeviceVolume.ebs(200, {
          volumeType: ec2.EbsDeviceVolumeType.GP3,
          encrypted: true,
          deleteOnTermination: true,
        }),
      }],
    });

    // A group of at most one spot node. When AWS reclaims it, the group asks
    // for another. No max price is set, so the ceiling is the on-demand rate.
    const asg = new autoscaling.AutoScalingGroup(this, 'Group', {
      vpc,
      vpcSubnets: { subnetType: ec2.SubnetType.PUBLIC },
      minCapacity: 0,
      maxCapacity: 1,
      desiredCapacity: props.desired,
      mixedInstancesPolicy: {
        launchTemplate,
        instancesDistribution: {
          onDemandBaseCapacity: 0,
          onDemandPercentageAboveBaseCapacity: 0,
          spotAllocationStrategy: autoscaling.SpotAllocationStrategy.PRICE_CAPACITY_OPTIMIZED,
        },
        launchTemplateOverrides: [{ instanceType: new ec2.InstanceType(INSTANCE_TYPE) }],
      },
    });

    new cdk.CfnOutput(this, 'GroupName', { value: asg.autoScalingGroupName });
    new cdk.CfnOutput(this, 'NodeRoleName', { value: role.roleName });
  }
}
