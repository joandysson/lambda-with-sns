#!/usr/bin/env bash

if ! command -v aws >/dev/null 2>&1; then
    echo 'aws cli is not installed'
    exit 1
fi

# Build from the audited lockfile every time; never reuse a stale archive.
for tool in npm zip; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "$tool is not installed" >&2
        exit 1
    fi
done

npm ci --omit=dev || exit 1
rm -f function.zip
zip -rq function.zip index.js elastic package.json package-lock.json node_modules || exit 1

printf 'Creating the SNS topic\n'
aws --no-cli-pager --endpoint-url=http://0.0.0.0:4566 sns create-topic --name events-topic

printf 'Uploading function.zip to AWS Lambda and creating lambda function\n'
aws --no-cli-pager --endpoint-url=http://0.0.0.0:4566 lambda create-function --function-name events-lambda \
    --zip-file fileb://function.zip --handler index.handler --runtime nodejs12.x --role _

printf 'Subscribing lambda to SNS topic\n'
aws --no-cli-pager --endpoint-url=http://0.0.0.0:4566 sns subscribe --topic-arn arn:aws:sns:us-east-1:000000000000:events-topic --protocol lambda \
--notification-endpoint arn:aws:lambda:us-east-1:000000000000:function:events-lambda


read -p 'Would you like to send a test message to the SNS topic? (y/n) ' -n 1 -r

if [[ $REPLY =~ ^[Yy]$ ]]; then
    aws --no-cli-pager sns publish --endpoint-url=http://0.0.0.0:4566 --topic-arn arn:aws:sns:us-east-1:000000000000:events-topic \
    --message '{"name":"test", "user_id":1, "properties": {"nickname": "test-user1", "job": "Software engineer"}}'
fi
