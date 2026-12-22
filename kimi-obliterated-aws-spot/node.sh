#!/bin/bash
# Start, stop or inspect the Kimi spot node without touching CDK.
#
#   ./node.sh status   what is running, and the last spot price in its zone
#   ./node.sh down     scale the group to 0: the GPU node is terminated and stops billing
#   ./node.sh up       scale the group to 1: AWS launches a node, which boots itself from the bucket
#
# Terminating the instance in the EC2 console does NOT stop it: the Auto Scaling
# group launches a replacement. Use "down".
# After "down", the EBS volume and the S3 bucket still exist and still bill.
# To remove everything: cd infra && npx cdk destroy --all -c sshCidr=<your-ip>/32
#
# Usage: AWS_PROFILE=<profile> ./node.sh {status|down|up}
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_REGION:-us-east-1} AWS_PAGER=""
GROUP=$(aws autoscaling describe-auto-scaling-groups \
  --filters Name=tag:Project,Values=kimi-spot \
  --query 'AutoScalingGroups[0].AutoScalingGroupName' --output text)
[ -n "$GROUP" ] && [ "$GROUP" != None ] || { echo "no kimi-spot Auto Scaling group found" >&2; exit 1; }
case "${1:-status}" in
  status)
    aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$GROUP" \
      --query 'AutoScalingGroups[0].{desired:DesiredCapacity,instances:length(Instances)}' --output text | awk '{print "group: desired="$1" instances="$2}'
    aws ec2 describe-instances --filters Name=tag:Project,Values=kimi-spot Name=instance-state-name,Values=pending,running,shutting-down \
      --query 'Reservations[].Instances[].[State.Name,InstanceType,Placement.AvailabilityZone,LaunchTime]' --output text | sed 's/^/node: /'
    aws ec2 describe-spot-price-history --instance-types p6-b300.48xlarge --product-descriptions "Linux/UNIX" \
      --availability-zone us-east-1b --max-items 1 --query 'SpotPriceHistory[0].[SpotPrice,Timestamp]' --output text | head -1 | sed 's/^/last spot price (USD\/hr, time): /'
    ;;
  down) aws autoscaling set-desired-capacity --auto-scaling-group-name "$GROUP" --desired-capacity 0 && echo "scaling to 0; the node will terminate" ;;
  up)   aws autoscaling set-desired-capacity --auto-scaling-group-name "$GROUP" --desired-capacity 1 && echo "scaling to 1; a node will launch if spot capacity is available" ;;
  *) echo "usage: $0 {status|down|up}" >&2; exit 2 ;;
esac
