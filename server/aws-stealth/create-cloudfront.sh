#!/usr/bin/env bash
# ==============================================================================
# Skynet Shield — 1-Command AWS CloudShell Distribution Creator
# Run this inside AWS CloudShell (top-right terminal icon in AWS Console!)
# to create a WebSocket-ready CloudFront Distribution with zero misclicks.
#
# Usage:
#   bash create-cloudfront.sh ec2-xx-xx-xx-xx.compute-1.amazonaws.com
# ==============================================================================
set -euo pipefail

ORIGIN_DNS="${1:-}"
if [[ -z "$ORIGIN_DNS" ]]; then
  echo "Usage: bash create-cloudfront.sh <your-ec2-public-dns-name>"
  echo "Example: bash create-cloudfront.sh ec2-54-210-12-34.compute-1.amazonaws.com"
  exit 1
fi

CALLER_REF="skynet-cf-$(date +%s)"

# Official AWS Managed Policy IDs:
#   CachingDisabled           = 4135ea2d-6df8-44a3-9df3-4b5a84be39ad
#   AllViewerExceptHostHeader = b689b0a8-53d0-40ab-baf2-68738e2966ac
DIST_CONFIG=$(cat <<EOF
{
  "CallerReference": "${CALLER_REF}",
  "Comment": "Static Academic Content Edge",
  "Enabled": true,
  "PriceClass": "PriceClass_All",
  "HttpVersion": "http2",
  "IsIPV6Enabled": true,
  "Origins": {
    "Quantity": 1,
    "Items": [
      {
        "Id": "ec2-origin-8080",
        "DomainName": "${ORIGIN_DNS}",
        "CustomOriginConfig": {
          "HTTPPort": 8080,
          "HTTPSPort": 443,
          "OriginProtocolPolicy": "http-only",
          "OriginSslProtocols": {
            "Quantity": 1,
            "Items": ["TLSv1.2"]
          },
          "OriginReadTimeout": 60,
          "OriginKeepaliveTimeout": 60
        }
      }
    ]
  },
  "DefaultCacheBehavior": {
    "TargetOriginId": "ec2-origin-8080",
    "ViewerProtocolPolicy": "redirect-to-https",
    "AllowedMethods": {
      "Quantity": 7,
      "Items": ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"],
      "CachedMethods": {
        "Quantity": 2,
        "Items": ["GET", "HEAD"]
      }
    },
    "Compress": false,
    "CachePolicyId": "4135ea2d-6df8-44a3-9df3-4b5a84be39ad",
    "OriginRequestPolicyId": "b689b0a8-53d0-40ab-baf2-68738e2966ac"
  }
}
EOF
)

echo "Creating WebSocket-enabled AWS CloudFront Distribution..."
CF_DOMAIN=$(aws cloudfront create-distribution \
  --distribution-config "$DIST_CONFIG" \
  --query 'Distribution.DomainName' \
  --output text)

echo ""
echo "====================================================================="
echo "  CLOUDFRONT DISTRIBUTION CREATED: ${CF_DOMAIN}"
echo "====================================================================="
echo "Wait ~2 minutes for status 'Deployed', then SSH into your EC2 VM and run:"
echo "  sudo skynet-link-cloudfront ${CF_DOMAIN}"
echo ""
