resource "aws_security_group" "k3s_sg" {
  name        = "k3s-argocd-sg"
  description = "Allow SSH, HTTP/HTTPS and NodePorts for ArgoCD"
  ingress { from_port = 22    to_port = 22    protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  ingress { from_port = 80    to_port = 80    protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  ingress { from_port = 443   to_port = 443   protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  ingress { from_port = 30080 to_port = 30080 protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  egress  { from_port = 0     to_port = 0     protocol = "-1"  cidr_blocks = ["0.0.0.0/0"] }
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["137112412989"]
  filter { name = "name" values = ["al2023-ami-*-x86_64"] }
}

resource "aws_instance" "k3s" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = "t3.small"
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.k3s_sg.id]
  key_name                    = var.key_name

  user_data = <<'BASH'
#!/bin/bash
set -e
dnf update -y
dnf install -y curl git
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--write-kubeconfig-mode 644" sh -
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
for i in {1..30}; do kubectl get nodes && break || sleep 5; done
kubectl create namespace argocd || true
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl patch svc argocd-server -n argocd -p '{"spec":{"type":"NodePort","ports":[{"port":80,"targetPort":8080,"nodePort":30080}]}}'
BASH

  tags = { Name = "k3s-argocd-primary" }
}

output "argocd_url" { value = "http://${aws_instance.k3s.public_ip}:30080" }
