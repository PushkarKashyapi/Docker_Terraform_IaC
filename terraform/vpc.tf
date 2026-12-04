
# ------------------------------------------
# 1. AVAILABILITY ZONES
# ------------------------------------------

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  cluster_name = "secure-vault-eks"

  azs = slice(
    data.aws_availability_zones.available.names,
    0,
    2
  )

  public_subnets = {
    public_a = {
      cidr = "10.0.1.0/24"
      az   = local.azs[0]
    }
    public_b = {
      cidr = "10.0.2.0/24"
      az   = local.azs[1]
    }
  }

  private_subnets = {
    private_a = {
      cidr = "10.0.11.0/24"
      az   = local.azs[0]
    }
    private_b = {
      cidr = "10.0.12.0/24"
      az   = local.azs[1]
    }
  }
}

# ------------------------------------------
# 2. VPC
# ------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-vault-vpc"
  }
}

# ------------------------------------------
# 3. INTERNET GATEWAY
# ------------------------------------------

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "secure-vault-igw"
  }
}

# ------------------------------------------
# 4. PUBLIC SUBNETS
# ------------------------------------------

resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = true

  tags = {
    Name = each.key

    "kubernetes.io/role/elb"                      = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }
}

# ------------------------------------------
# 5. PRIVATE SUBNETS
# ------------------------------------------

resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az

  tags = {
    Name = each.key

    "kubernetes.io/role/internal-elb"             = "1"
    "kubernetes.io/cluster/${local.cluster_name}" = "shared"
  }
}

# ------------------------------------------
# 6. PUBLIC ROUTE TABLE
# ------------------------------------------

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "secure-vault-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ------------------------------------------
# 7. NAT GATEWAY
# ------------------------------------------

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "secure-vault-nat-eip"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public["public_a"].id

  depends_on = [
    aws_internet_gateway.main
  ]

  tags = {
    Name = "secure-vault-nat"
  }
}

# ------------------------------------------
# 8. PRIVATE ROUTE TABLE
# ------------------------------------------

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "secure-vault-private-rt"
  }
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}
