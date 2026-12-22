#!/usr/bin/env node
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as cdk from 'aws-cdk-lib';
import { StorageStack } from '../lib/storage-stack';
import { ComputeStack } from '../lib/compute-stack';

// Two stacks so the GPU node can be torn down without losing the cached weights.
//   KimiSpotStorage: S3 bucket + EBS volume holding the model weights.
//   KimiSpotCompute: network, firewall, node role, and a spot Auto Scaling group of one.
//
// Context (pass with -c, none of it is committed):
//   sshCidr     required for Compute. The one address allowed to SSH in, e.g. 203.0.113.7/32
//   pubKeyPath  path to the SSH public key to install (default ~/.ssh/kimi_spot.pub)
//   desired     1 to run the node, 0 to stop paying for it (default 0)
//   az          availability zone for the node and the volume (default us-east-1b)

const app = new cdk.App();
const env = { account: process.env.CDK_DEFAULT_ACCOUNT, region: 'us-east-1' };
const az: string = app.node.tryGetContext('az') ?? 'us-east-1b';

cdk.Tags.of(app).add('Project', 'kimi-spot');

const storage = new StorageStack(app, 'KimiSpotStorage', { env, az });

const sshCidr: string | undefined = app.node.tryGetContext('sshCidr');
if (sshCidr) {
  const pubKeyPath: string =
    app.node.tryGetContext('pubKeyPath') ?? path.join(os.homedir(), '.ssh', 'kimi_spot.pub');
  new ComputeStack(app, 'KimiSpotCompute', {
    env,
    az,
    sshCidr,
    publicKey: fs.readFileSync(pubKeyPath, 'utf8').trim(),
    desired: Number(app.node.tryGetContext('desired') ?? 0),
    bucket: storage.bucket,
    volumeId: storage.volumeId,
  });
}
