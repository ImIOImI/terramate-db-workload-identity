#!/usr/bin/env bash
# ExecCredential for a MiniStack EKS cluster: make/eks-token.sh <cluster> <account> [role-arn]
# MiniStack's token webhook, like EKS, only accepts tokens presigned for
# https://sts.<region>.amazonaws.com, so the endpoint override applies to the
# AssumeRole call only, never to get-token's presign.
set -euo pipefail
cluster=$1 account=$2 role=${3:-}
unset AWS_SESSION_TOKEN AWS_PROFILE AWS_ENDPOINT_URL AWS_ENDPOINT_URL_STS AWS_ENDPOINT_URL_EKS
export AWS_ACCESS_KEY_ID=$account AWS_SECRET_ACCESS_KEY=test AWS_REGION=${AWS_REGION:-us-east-1}
if [[ -n $role ]]; then
  read -r key secret token < <(aws --endpoint-url "${MINISTACK_ENDPOINT:-http://localhost:4566}" sts assume-role \
    --role-arn "$role" --role-session-name eks-token \
    --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)
  export AWS_ACCESS_KEY_ID=$key AWS_SECRET_ACCESS_KEY=$secret AWS_SESSION_TOKEN=$token
fi
exec aws eks get-token --cluster-name "$cluster" --output json
