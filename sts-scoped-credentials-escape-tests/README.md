# STS GetScopedCredentials: escape-test lab

A small, private lab for testing what an AWS STS `GetScopedCredentials` session can and cannot do. Article link: to be added after publication.

Use a sandbox account. Nothing here is meant for production.

## What it creates

One CloudFormation stack (`sts-scoped-credentials-lab.yaml`):

- An EC2 workspace (default `t3.micro`, Amazon Linux 2023, IMDSv2 required, encrypted gp3 volume) reachable only through Session Manager. No inbound rules.
- VPC interface endpoints for `ssm`, `ssmmessages`, `ec2messages` and `sts`, plus an optional S3 gateway endpoint, so the workspace works in a VPC with no internet path.
- A workspace IAM role (the "parent" session) that may call `sts:GetScopedCredentials`, list buckets, use the lab bucket, and assume exactly one target role.
- A target IAM role (S3 read-only) that trusts only the workspace role.
- A private, encrypted S3 bucket for the tests.

## Parameters

| Parameter | Notes |
|---|---|
| VpcId, SubnetId | A VPC and subnet for the workspace and endpoints |
| VpcCidr | Used to allow HTTPS from the VPC to the endpoints |
| RouteTableId | Optional. Set it to create the free S3 gateway endpoint (needed for the S3 probe tests and for `dnf` updates, because there is no internet path) |
| InstanceType | `t3.micro` (default), `t3.small`, `t4g.micro` (if you choose `t4g.micro`, use an arm64 AMI parameter) |
| LatestAmiId | SSM parameter for the AL2023 AMI |

## Cost

Interface endpoints are billed per endpoint-hour and per GB processed, and the instance is billed per hour. This is an estimate, not a bill: check current pricing for your Region at https://aws.amazon.com/privatelink/pricing/ and https://aws.amazon.com/ec2/pricing/on-demand/ before you deploy. Delete the stack when you are done.

## Run the tests

1. Deploy the stack, then open a Session Manager session to the `InstanceId` output.
2. Copy `scripts/lab-helpers.sh` to the instance and `. ./lab-helpers.sh`.
3. Export the role credentials and the values from the stack outputs:

```bash
base
export AWS_DEFAULT_REGION=us-east-1
TR=<TargetRoleArn output>
B=<LabBucketName output>
```

4. Scope the session, then try things the scope does not allow:

```bash
P3='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"s3:ListAllMyBuckets","Resource":"*"}]}'
scope "$P3" 900 > /tmp/scope.out        # do not pipe scope; see the note in the script
grep -o 'ScopedPoliciesCount>[0-9]' /tmp/scope.out

sc aws s3api list-objects-v2 --bucket "$B"                    # expect AccessDenied
sc aws sts assume-role --role-arn "$TR" --role-session-name t2 # expect AccessDenied
```

5. Repeat with `policies/scope-allows-assumerole.json` as the scope to see the escape, and with `policies/scope-hardened-deny.json` for the explicit-deny pattern.

Notes on the helper:

- The AWS CLI in the Amazon Linux 2023 repo was 2.33.0 on 2026-11-28 and had no `sts get-scoped-credentials` command, so the helper signs the query API call with `curl --aws-sigv4`. If your CLI supports the command, use it instead.
- The `sc` helper refuses to run when the scope call failed. During the original run, an empty scope variable silently fell back to the instance role and produced a false result. The guard prevents that.
- EC2 and IAM API calls hang from this VPC because it has no endpoints for them. Use S3 and STS as probes.

## Results from the original run (2026-11-28, us-east-1)

See the article for the full table and CloudTrail evidence. The original run used the same template under earlier resource names. This version only renames resources and descriptions and has been linted with cfn-lint.

## Clean up

1. Empty the lab bucket (`aws s3 rm s3://<bucket> --recursive`), including any bucket policy you added.
2. Delete the stack: `aws cloudformation delete-stack --stack-name sts-scoped-creds-lab`.
3. Confirm the endpoints, instance and roles are gone.

## Licence

MIT, see the LICENSE file in the repository root.

## Evidence

Redacted screenshots from the run are in [`images/`](images/): the escape attempts, the fourth-layer rejection, the hardened-policy test, and the two CloudTrail events (`GetScopedCredentials` and the escaping `AssumeRole`). Account IDs, IP addresses and session tokens are blacked out. The architecture diagram is `images/escape-diagram.png` (SVG source alongside).
