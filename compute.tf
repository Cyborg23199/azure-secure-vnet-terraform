resource "azurerm_public_ip" "dmz" {
  name                = "pip-dmz-web-${var.project_name}-${var.environment}-01"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.common_tags
}

resource "azurerm_network_interface" "dmz" {
  name                = "nic-dmz-web-01"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.public.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.dmz.id
  }
}

resource "azurerm_linux_virtual_machine" "dmz" {
  name                = "vm-dmz-web-01"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = "Standard_B2ats_v2"
  admin_username      = var.admin_username
  network_interface_ids = [
    azurerm_network_interface.dmz.id,
  ]
  tags = var.common_tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  # Install Nginx automatically on first boot to verify DMZ HTTP exposure
  custom_data = base64encode(<<-EOF
              #!/bin/bash
              apt-get update -y
              apt-get install -y nginx openssl

              mkdir -p /etc/nginx/ssl
              openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
                -keyout /etc/nginx/ssl/nginx.key \
                -out /etc/nginx/ssl/nginx.crt \
                -subj "/C=PL/ST=Slaskie/L=Katowice/O=secureVnetProject/CN=dmz-web-01"

              cat <<'NGINX_CONF' > /etc/nginx/sites-available/default
              server {
                  listen 80 default_server;
                  server_name _;
                  return 301 https://$host$request_uri;
              }

              server {
                  listen 443 ssl default_server;
                  server_name _;

                  ssl_certificate /etc/nginx/ssl/nginx.crt;
                  ssl_certificate_key /etc/nginx/ssl/nginx.key;
                  ssl_protocols TLSv1.2 TLSv1.3;

                  root /var/www/html;
                  index index.html;
              }
              NGINX_CONF

              echo "<h1>DMZ Web Server (HTTPS/TLS) - Azure Secure VNet</h1>" > /var/www/html/index.html
              systemctl enable nginx
              systemctl restart nginx
              EOF
  )

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}

resource "azurerm_network_interface" "private" {
  name                = "nic-private-app-01"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.private.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "private" {
  name                = "vm-private-app-01"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = "Standard_B2ats_v2"
  admin_username      = var.admin_username
  network_interface_ids = [
    azurerm_network_interface.private.id,
  ]
  tags = var.common_tags

  # Workload identity for Key Vault / Storage access (no secrets on disk).
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}