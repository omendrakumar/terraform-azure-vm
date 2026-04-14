provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "omu" {
  name     = "omendrapractice"
  location = "East US"
}
resource "azurerm_resource_group" "omu_vm_rg" {
  name     = "omendrapractice-vm"
  location = "East US 2"
}

resource "azurerm_storage_account" "omu1" {
  name                     = "omendrastorage"
  resource_group_name      = azurerm_resource_group.omu.name
  location                 = azurerm_resource_group.omu.location

  account_replication_type = "LRS"
  account_tier             = "Standard"
}
resource "azurerm_storage_container" "omu2" {
  name                  = "omendra"
  storage_account_id = azurerm_storage_account.omu1.id
  container_access_type = "blob"
}
resource "azurerm_storage_container" "omu3" {
  name                  = "omendra1"
  storage_account_id = azurerm_storage_account.omu1.id
  container_access_type = "blob"
}
resource "azurerm_storage_blob" "excel_blob" {
  name                   = "report.xlsx"
  storage_account_name   = azurerm_storage_account.omu1.name
  storage_container_name = azurerm_storage_container.omu3.name
  type                   = "Block"
  source                 = "C:\\Users\\Lenovo\\Pictures\\Screenshots\\om.jpeg"
}
resource "azurerm_storage_blob" "photo_blob" {
  name                   = "photo.jpg"
  storage_account_name   = azurerm_storage_account.omu1.name
  storage_container_name = azurerm_storage_container.omu2.name
  type                   = "Block"
  source                 = "C:\\Devops\\terraform1\\12 apr\\report.xlsx"
}


output "excel_blob_url" {
  value = azurerm_storage_blob.excel_blob.url
}
output "photo_blob_url" {
  value = azurerm_storage_blob.photo_blob.url
}
resource "azurerm_virtual_network" "omu_vnet" {
  name                = "omu-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.omu_vm_rg.location
  resource_group_name = azurerm_resource_group.omu_vm_rg.name
}

resource "azurerm_subnet" "omu_subnet" {
  name                 = "omu-subnet"
  resource_group_name  = azurerm_resource_group.omu_vm_rg.name
  virtual_network_name = azurerm_virtual_network.omu_vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}
resource "azurerm_public_ip" "omu_ip" {
  name                = "omu-public-ip"
  location            = azurerm_resource_group.omu_vm_rg.location
  resource_group_name = azurerm_resource_group.omu_vm_rg.name
  allocation_method   = "Static"
  sku = "Standard"
}
resource "azurerm_network_interface" "omu_nic" {
  name                = "omu-nic"
  location            = azurerm_resource_group.omu_vm_rg.location
  resource_group_name = azurerm_resource_group.omu_vm_rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.omu_subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.omu_ip.id
  }
}

resource "azurerm_network_security_group" "omu_nsg" {
  name                = "omu-nsg"
  location            = azurerm_resource_group.omu_vm_rg.location
  resource_group_name = azurerm_resource_group.omu_vm_rg.name

  security_rule {
    name                       = "SSH"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "HTTP"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  
security_rule {
  name                       = "NodeExporter"
  priority                   = 1003
  direction                  = "Inbound"
  access                     = "Allow"
  protocol                   = "Tcp"
  source_port_range          = "*"
  destination_port_range     = "9100"
  source_address_prefix      = "*"
  destination_address_prefix = "*"
}
security_rule {
  name                       = "Prometheus"
  priority                   = 1004
  direction                  = "Inbound"
  access                     = "Allow"
  protocol                   = "Tcp"
  source_port_range          = "*"
  destination_port_range     = "9090"
  source_address_prefix      = "*"
  destination_address_prefix = "*"
}
}

resource "azurerm_network_interface_security_group_association" "omu_nic_assoc" {
  network_interface_id      = azurerm_network_interface.omu_nic.id
  network_security_group_id = azurerm_network_security_group.omu_nsg.id
}
resource "azurerm_linux_virtual_machine" "omu_vm" {
  name                = "omu-vm"
  resource_group_name = azurerm_resource_group.omu_vm_rg.name
  location            = azurerm_resource_group.omu_vm_rg.location
  size                = "Standard_D2s_v3"
  admin_username      = "azureuser"
  admin_password      = "Varomu@08112023"
  disable_password_authentication = false

  network_interface_ids = [
    azurerm_network_interface.omu_nic.id,
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }
}
output "vm_public_ip" {
  value = azurerm_public_ip.omu_ip.ip_address
}

resource "azurerm_virtual_machine_extension" "setup_all" {
  name                 = "setup-all"
  virtual_machine_id   = azurerm_linux_virtual_machine.omu_vm.id
  publisher            = "Microsoft.Azure.Extensions"
  type                 = "CustomScript"
  type_handler_version = "2.0"

  settings = <<SETTINGS
{
  "commandToExecute": "sudo apt-get update && sudo apt-get install -y nginx wget && echo '<h1>Hello from Terraform + Monitoring!</h1>' | sudo tee /var/www/html/index.html && cd /tmp && wget https://github.com/prometheus/node_exporter/releases/latest/download/node_exporter-1.8.0.linux-amd64.tar.gz && tar -xvf node_exporter-*.tar.gz && cd node_exporter-* && ./node_exporter &"
}
SETTINGS
}