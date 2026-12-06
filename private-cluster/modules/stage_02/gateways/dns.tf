# Split-horizon DNS (same apex, two Route53 zones):
#   - public:  existing zone, looked up only — ACM validation and public app records
#   - private: created here and associated with the VPC. VPN clients resolve through VPC DNS (10.0.0.2),
#              so inside the VPC this zone fully shadows the public one: every name used from the VPN
#              (internal and public apps) needs a record here.

resource "aws_route53_zone" "private" {
  name = var.hosted_zone_name

  # Deletes leftover records on destroy instead of failing with HostedZoneNotEmpty
  force_destroy = true

  vpc {
    vpc_id = var.vpc_id
  }

  tags = {
    Name = "${var.hosted_zone_name}-private-${var.env}"
  }
}

data "aws_route53_zone" "public" {
  name         = var.hosted_zone_name
  private_zone = false # two zones share this name, pick the public one explicitly
}
