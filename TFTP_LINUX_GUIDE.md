# Guia de Instalação do Servidor TFTP no Linux

## Visão Geral

Este guia fornece instruções completas para configurar um servidor TFTP no Linux para gerenciar telefones Cisco 7942G com firmware SIP 8.5.4.

## Índice

1. [Requisitos](#requisitos)
2. [Instalação do Servidor TFTP](#instalação-do-servidor-tftp)
3. [Configuração do Servidor](#configuração-do-servidor)
4. [Preparação dos Arquivos](#preparação-dos-arquivos)
5. [Inicialização e Gerenciamento](#inicialização-e-gerenciamento)
6. [Troubleshooting](#troubleshooting)

---

## Requisitos

- Sistema Linux (Ubuntu, Debian, CentOS, RHEL, etc.)
- Acesso root ou sudo
- Arquivos de firmware descompactados do `firmware.rar`
- Endereço IP estático na rede dos telefones

## Instalação do Servidor TFTP

### Ubuntu/Debian

```bash
# Atualizar repositórios
sudo apt update

# Instalar tftpd-hpa (recomendado)
sudo apt install tftpd-hpa

# Ou instalar atftp (alternativa)
# sudo apt install atftpd
```

### CentOS/RHEL/Fedora

```bash
# Atualizar repositórios
sudo yum update
# ou para versões mais recentes: sudo dnf update

# Instalar tftp-server
sudo yum install tftp-server xinetd
# ou: sudo dnf install tftp-server xinetd
```

### Arch Linux

```bash
# Instalar tftp-hpa
sudo pacman -S tftp-hpa
```

## Configuração do Servidor

### Método 1: tftpd-hpa (Recomendado)

#### 1. Criar diretório TFTP

```bash
# Criar diretório para arquivos TFTP
sudo mkdir -p /srv/tftp

# Definir permissões
sudo chmod 755 /srv/tftp
sudo chown -R tftp:tftp /srv/tftp
```

#### 2. Configurar o serviço

Editar o arquivo de configuração:

```bash
sudo nano /etc/default/tftpd-hpa
```

Configuração recomendada:

```bash
# /etc/default/tftpd-hpa

TFTP_USERNAME="tftp"
TFTP_DIRECTORY="/srv/tftp"
TFTP_ADDRESS="0.0.0.0:69"
TFTP_OPTIONS="--secure --create"
```

**Opções explicadas:**
- `--secure`: Restringe o acesso apenas ao diretório TFTP
- `--create`: Permite criação de novos arquivos (útil para logs)
- `--verbose`: Adicione para logs detalhados (opcional)

#### 3. Reiniciar o serviço

```bash
# Reiniciar o serviço
sudo systemctl restart tftpd-hpa

# Habilitar para iniciar com o sistema
sudo systemctl enable tftpd-hpa

# Verificar status
sudo systemctl status tftpd-hpa
```

### Método 2: atftpd (Alternativa)

#### 1. Criar diretório TFTP

```bash
sudo mkdir -p /srv/tftp
sudo chmod 755 /srv/tftp
```

#### 2. Configurar o serviço

Editar o arquivo de configuração:

```bash
sudo nano /etc/default/atftpd
```

Configuração:

```bash
USE_INETD=false
OPTIONS="--tftpd-timeout 300 --retry-timeout 5 --maxthread 100 --verbose=5 --daemon --port 69 --bind-address 0.0.0.0 /srv/tftp"
```

#### 3. Reiniciar o serviço

```bash
sudo systemctl restart atftpd
sudo systemctl enable atftpd
sudo systemctl status atftpd
```

### Método 3: tftp-server com xinetd (CentOS/RHEL)

#### 1. Configurar xinetd

Criar arquivo de configuração:

```bash
sudo nano /etc/xinetd.d/tftp
```

Conteúdo:

```bash
service tftp
{
    socket_type             = dgram
    protocol                = udp
    wait                    = yes
    user                    = root
    server                  = /usr/sbin/in.tftpd
    server_args             = -s /var/lib/tftpboot
    disable                 = no
    per_source              = 11
    cps                     = 100 2
    flags                   = IPv4
}
```

#### 2. Criar diretório e iniciar serviços

```bash
sudo mkdir -p /var/lib/tftpboot
sudo chmod 755 /var/lib/tftpboot

sudo systemctl start xinetd
sudo systemctl enable xinetd
```

## Preparação dos Arquivos

### 1. Extrair o firmware

```bash
# Instalar unrar se necessário
sudo apt install unrar  # Ubuntu/Debian
# sudo yum install unrar  # CentOS/RHEL

# Extrair firmware
cd /home/user/cisco7942g-8.5-sip
unrar x firmware.rar

# Copiar arquivos para o TFTP
sudo cp -r Cisco_7942G/* /srv/tftp/
sudo cp -r CONFIG/* /srv/tftp/
```

### 2. Ajustar permissões

```bash
# Definir proprietário correto
sudo chown -R tftp:tftp /srv/tftp/*

# Definir permissões de leitura
sudo find /srv/tftp -type f -exec chmod 644 {} \;
sudo find /srv/tftp -type d -exec chmod 755 {} \;
```

### 3. Estrutura de diretórios esperada

```
/srv/tftp/
├── firmware/
│   ├── apps42.8-5-4TH1-6.sbn
│   ├── cvm42sip.8-5-4TH1-6.sbn
│   ├── cnu42.8-5-4TH1-6.sbn
│   ├── dsp42.8-5-4TH1-6.sbn
│   ├── jar42sip.8-5-4TH1-6.sbn
│   ├── SIP42.8-5-4S.loads
│   ├── term42.default.loads
│   └── ...
├── SEP<MACADDRESS>.cnf.xml
├── XMLDefault.cnf.xml
└── dialplan.xml (opcional)
```

## Configuração do Firewall

### UFW (Ubuntu/Debian)

```bash
# Permitir TFTP (porta 69 UDP)
sudo ufw allow 69/udp

# Recarregar firewall
sudo ufw reload
```

### firewalld (CentOS/RHEL/Fedora)

```bash
# Adicionar serviço TFTP
sudo firewall-cmd --permanent --add-service=tftp

# Ou adicionar porta diretamente
sudo firewall-cmd --permanent --add-port=69/udp

# Recarregar firewall
sudo firewall-cmd --reload
```

### iptables

```bash
# Permitir TFTP
sudo iptables -A INPUT -p udp --dport 69 -j ACCEPT

# Salvar regras
sudo iptables-save > /etc/iptables/rules.v4
```

## Inicialização e Gerenciamento

### Comandos úteis

```bash
# Verificar status do serviço
sudo systemctl status tftpd-hpa

# Reiniciar serviço
sudo systemctl restart tftpd-hpa

# Parar serviço
sudo systemctl stop tftpd-hpa

# Ver logs em tempo real
sudo journalctl -u tftpd-hpa -f

# Ver últimas 50 linhas do log
sudo journalctl -u tftpd-hpa -n 50
```

### Testar o servidor TFTP

#### De outra máquina na rede:

```bash
# Instalar cliente TFTP
sudo apt install tftp-hpa  # Ubuntu/Debian

# Testar download
tftp <IP_DO_SERVIDOR>
tftp> get XMLDefault.cnf.xml
tftp> quit
```

#### Da própria máquina:

```bash
cd /tmp
tftp localhost
tftp> get XMLDefault.cnf.xml
tftp> quit
ls -l XMLDefault.cnf.xml
```

## Preparação dos Telefones Cisco

### 1. Obter o endereço MAC

O endereço MAC está na etiqueta do telefone no formato: `XX:XX:XX:XX:XX:XX`

### 2. Configurar DHCP (Opcional mas recomendado)

Configure sua opção 66 do DHCP para apontar para o servidor TFTP:

**Exemplo dnsmasq:**

```bash
dhcp-option=66,"192.168.1.10"  # IP do servidor TFTP
```

**Exemplo ISC DHCP Server:**

```bash
option tftp-server-name "192.168.1.10";
```

### 3. Resetar o telefone para configuração de fábrica

1. Desconecte o cabo de rede
2. Pressione e segure `#` enquanto reconecta o cabo
3. Continue segurando até todas as luzes piscarem
4. Pressione: `123456789*0#`
5. O telefone irá resetar

### 4. Configurar o servidor TFTP no telefone (se não usar DHCP)

1. Pressione o botão de configuração (ícone de engrenagem)
2. Navegue até: Network Configuration > IPv4 Configuration
3. Configure TFTP Server: `192.168.1.10` (IP do seu servidor)
4. Salve e reinicie o telefone

## Troubleshooting

### Problema: Telefone não encontra o servidor TFTP

**Soluções:**

1. Verificar se o serviço está rodando:
   ```bash
   sudo systemctl status tftpd-hpa
   ```

2. Verificar firewall:
   ```bash
   sudo ufw status
   sudo netstat -ulnp | grep :69
   ```

3. Testar conectividade:
   ```bash
   ping <IP_DO_TELEFONE>
   tftp <IP_DO_SERVIDOR>
   ```

### Problema: Arquivos não são baixados

**Soluções:**

1. Verificar permissões:
   ```bash
   ls -la /srv/tftp/
   sudo chmod 644 /srv/tftp/*
   ```

2. Verificar proprietário:
   ```bash
   sudo chown -R tftp:tftp /srv/tftp/
   ```

3. Verificar logs:
   ```bash
   sudo journalctl -u tftpd-hpa -f
   ```

### Problema: Arquivo SEP não encontrado

O telefone procura por `SEP<MACADDRESS>.cnf.xml` onde MAC é sem separadores.

**Exemplo:**
- MAC do telefone: `00:11:22:33:44:55`
- Arquivo necessário: `SEP001122334455.cnf.xml`

```bash
# Verificar se o arquivo existe
ls -la /srv/tftp/SEP*.cnf.xml
```

### Problema: Erro de permissão negada

```bash
# Redefina todas as permissões
sudo chown -R tftp:tftp /srv/tftp
sudo chmod 755 /srv/tftp
sudo find /srv/tftp -type f -exec chmod 644 {} \;
sudo find /srv/tftp -type d -exec chmod 755 {} \;

# Reinicie o serviço
sudo systemctl restart tftpd-hpa
```

### Ver transferências em tempo real

```bash
# Logs detalhados
sudo journalctl -u tftpd-hpa -f

# Ou para tftpd-hpa com verbose
sudo nano /etc/default/tftpd-hpa
# Adicione --verbose às TFTP_OPTIONS
# TFTP_OPTIONS="--secure --create --verbose"

sudo systemctl restart tftpd-hpa
```

### Verificar porta aberta

```bash
# Verificar se a porta 69 está escutando
sudo netstat -ulnp | grep :69
# ou
sudo ss -ulnp | grep :69
```

## Monitoramento

### Script de monitoramento simples

Salve como `monitor_tftp.sh`:

```bash
#!/bin/bash
echo "Monitorando servidor TFTP..."
echo "Servidor: $(hostname -I | awk '{print $1}')"
echo "Status: $(systemctl is-active tftpd-hpa)"
echo ""
echo "Últimas 10 requisições:"
sudo journalctl -u tftpd-hpa -n 10 --no-pager
```

Execute:

```bash
chmod +x monitor_tftp.sh
./monitor_tftp.sh
```

## Backup e Manutenção

### Backup de configurações

```bash
# Criar backup
sudo tar -czf tftp_backup_$(date +%Y%m%d).tar.gz /srv/tftp/

# Restaurar backup
sudo tar -xzf tftp_backup_20231102.tar.gz -C /
```

### Limpeza de logs

```bash
# Limpar logs antigos (mais de 30 dias)
sudo journalctl --vacuum-time=30d
```

## Segurança

### Recomendações

1. **Isolar a rede**: Use VLAN separada para telefones VoIP
2. **Firewall**: Permita apenas a rede dos telefones
3. **Somente leitura**: Configure o TFTP em modo somente leitura quando possível
4. **Monitoramento**: Configure alertas para acessos suspeitos

### Exemplo de restrição de rede (iptables)

```bash
# Permitir TFTP apenas da rede 192.168.10.0/24
sudo iptables -A INPUT -p udp --dport 69 -s 192.168.10.0/24 -j ACCEPT
sudo iptables -A INPUT -p udp --dport 69 -j DROP
```

## Referências

- [Cisco 7942G Administração SIP](https://www.cisco.com/c/en/us/support/collaboration-endpoints/unified-ip-phone-7942g/model.html)
- [TFTPD-HPA Documentation](https://linux.die.net/man/8/tftpd)
- Firmware SIP 8.5.4 - Testado em 10/11/2022

## Suporte

Para problemas ou dúvidas:
1. Verifique os logs: `sudo journalctl -u tftpd-hpa -f`
2. Teste a conectividade de rede
3. Valide as configurações dos arquivos XML
4. Use os scripts de gerenciamento incluídos no repositório

---

**Última atualização:** Novembro 2024
