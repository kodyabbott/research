import * as cdk from 'aws-cdk-lib';
import * as ec2 from 'aws-cdk-lib/aws-ec2';
import * as s3 from 'aws-cdk-lib/aws-s3';
import { Construct } from 'constructs';

export interface StorageStackProps extends cdk.StackProps {
  az: string;
}

export class StorageStack extends cdk.Stack {
  public readonly bucket: s3.Bucket;
  public readonly volumeId: string;

  constructor(scope: Construct, id: string, props: StorageStackProps) {
    super(scope, id, props);

    // Regional copy of the weights. Works from any zone. The contents are a
    // cache of a public Hugging Face repo, so destroying the stack deletes them.
    this.bucket = new s3.Bucket(this, 'Weights', {
      blockPublicAccess: s3.BlockPublicAccess.BLOCK_ALL,
      encryption: s3.BucketEncryption.S3_MANAGED,
      enforceSSL: true,
      removalPolicy: cdk.RemovalPolicy.DESTROY,
      autoDeleteObjects: true,
      lifecycleRules: [{ abortIncompleteMultipartUploadAfter: cdk.Duration.days(2) }],
    });

    // Zonal fast path: a replacement node in the same zone attaches this and
    // loads without a copy step. gp3 defaults to 125 MiB/s, far too slow for
    // 1.5 TB, so throughput and IOPS are provisioned to the gp3 maximum.
    // CfnVolume is used directly so the 2,000 MiB/s setting is passed through
    // as written.
    const volume = new ec2.CfnVolume(this, 'WeightsVolume', {
      availabilityZone: props.az,
      size: 1700,
      volumeType: 'gp3',
      iops: 8000,
      throughput: 2000,
      encrypted: true,
    });
    volume.applyRemovalPolicy(cdk.RemovalPolicy.DESTROY);
    this.volumeId = volume.attrVolumeId;

    new cdk.CfnOutput(this, 'BucketName', { value: this.bucket.bucketName });
    new cdk.CfnOutput(this, 'VolumeId', { value: this.volumeId });
  }
}
