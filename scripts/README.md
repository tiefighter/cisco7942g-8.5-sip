# Scripts de Gerenciamento - Cisco 7942G SIP

Scripts para facilitar a instalação, configuração e gerenciamento de telefones Cisco 7942G com firmware SIP 8.5.4 no Linux.

## 📋 Índice

- [Scripts Disponíveis](#scripts-disponíveis)
- [Instalação](#instalação)
- [Uso Rápido](#uso-rápido)
- [Guia Detalhado](#guia-detalhado)

---

## 🔧 Scripts Disponíveis

### 1. setup_tftp.sh
**Instalação automática do servidor TFTP**

Instala e configura automaticamente o servidor TFTP no Linux, incluindo:
- Detecção automática da distribuição Linux
- Instalação do servidor TFTP apropriado
- Configuração de firewall
- Extração e configuração do firmware

**Uso:**
```bash
sudo ./setup_tftp.sh
```

**Suporta:**
- Ubuntu/Debian (tftpd-hpa)
- CentOS/RHEL/Fedora (tftp-server + xinetd)
- Arch Linux (tftp-hpa)

---

### 2. configure_phone.sh
**Configuração de telefones individuais**

Gera arquivos de configuração SEP*.cnf.xml personalizados para cada telefone.

**Modo Interativo:**
```bash
./configure_phone.sh
```

**Modo Linha de Comando:**
```bash
./configure_phone.sh \
  -m 00:11:22:33:44:55 \
  -s 192.168.1.10 \
  -p 5060 \
  -e 1001 \
  -u ramal1001 \
  -P senha123 \
  -n "Telefone Recepção"
```

**Parâmetros:**
- `-m MAC`: Endereço MAC do telefone
- `-s IP`: IP do servidor SIP
- `-p PORT`: Porta SIP (padrão: 5060)
- `-e EXT`: Número/Ramal
- `-u USER`: Nome de usuário SIP
- `-P PASS`: Senha SIP
- `-n NAME`: Nome de exibição
- `-t IP`: IP do servidor TFTP
- `-d DIR`: Diretório TFTP (padrão: /srv/tftp)

**Exemplo completo:**
```bash
# Configurar telefone da recepção
./configure_phone.sh \
  -m 00:1A:2B:3C:4D:5E \
  -s 192.168.10.100 \
  -e 2000 \
  -u recepcao \
  -P senhaSegura123 \
  -n "Recepção Principal"
```

---

### 3. update_firmware.sh
**Gerenciamento de firmware**

Gerencia a distribuição e atualização de firmware via TFTP.

**Comandos:**

```bash
# Extrair firmware do arquivo .rar
./update_firmware.sh --extract

# Verificar integridade dos arquivos
./update_firmware.sh --verify

# Listar arquivos de firmware
./update_firmware.sh --list

# Ajustar permissões
./update_firmware.sh --fix-perms

# Forçar atualização de telefone específico
./update_firmware.sh --update 001122334455

# Monitorar transferências TFTP
./update_firmware.sh --monitor

# Criar backup do firmware
./update_firmware.sh --backup

# Ver status geral
./update_firmware.sh --status

# Criar XMLDefault.cnf.xml
./update_firmware.sh --create-xml
```

**Exemplos práticos:**

```bash
# Primeira instalação
sudo ./update_firmware.sh --extract
sudo ./update_firmware.sh --fix-perms
./update_firmware.sh --verify

# Atualizar telefone específico
./update_firmware.sh --update 001A2B3C4D5E

# Monitorar em tempo real
./update_firmware.sh --monitor
```

---

### 4. monitor_tftp.sh
**Monitoramento do servidor TFTP**

Monitora requisições, transferências e status do servidor em tempo real.

**Comandos:**

```bash
# Monitorar em tempo real (padrão)
./monitor_tftp.sh
./monitor_tftp.sh --realtime

# Estatísticas das últimas 24 horas
./monitor_tftp.sh --stats

# Monitorar conexões de rede
./monitor_tftp.sh --connections

# Dashboard interativo
./monitor_tftp.sh --dashboard

# Verificar saúde do servidor
./monitor_tftp.sh --health

# Últimas N linhas do log
./monitor_tftp.sh --logs 100
```

**Características:**
- Logs coloridos em tempo real
- Detecção automática de transferências
- Estatísticas de uso
- Dashboard com auto-atualização
- Health check completo

**Exemplo de uso:**

```bash
# Verificar se tudo está funcionando
./monitor_tftp.sh --health

# Ver últimas atividades
./monitor_tftp.sh --stats

# Monitorar durante configuração de telefones
./monitor_tftp.sh --dashboard
```

---

### 5. manage_phones.sh
**Gerenciamento de múltiplos telefones**

Gerencia configurações, lista telefones e realiza operações em lote.

**Comandos:**

```bash
# Listar todos os telefones
./manage_phones.sh --list
./manage_phones.sh  # (padrão)

# Detalhes de um telefone
./manage_phones.sh --details 001122334455

# Remover telefone
./manage_phones.sh --remove 001122334455

# Exportar configurações
./manage_phones.sh --export

# Importar configurações
./manage_phones.sh --import /caminho/para/configs

# Atualização em lote
./manage_phones.sh --bulk-update

# Validar todas as configurações
./manage_phones.sh --validate

# Pesquisar telefone
./manage_phones.sh --search 1001
./manage_phones.sh --search "Recepção"
```

**Operações em lote disponíveis:**
1. Atualizar servidor SIP de todos os telefones
2. Atualizar versão de firmware
3. Atualizar servidor NTP

**Exemplos práticos:**

```bash
# Ver todos os telefones configurados
./manage_phones.sh

# Ver detalhes do telefone da recepção
./manage_phones.sh --details 001A2B3C4D5E

# Buscar por ramal
./manage_phones.sh --search 2001

# Exportar backup de todas as configurações
./manage_phones.sh --export

# Alterar servidor SIP de todos os telefones
./manage_phones.sh --bulk-update
# Escolha opção 1 e informe o novo IP

# Validar todas as configurações
./manage_phones.sh --validate
```

---

## 📦 Instalação

### 1. Tornar os scripts executáveis

```bash
cd scripts
chmod +x *.sh
```

### 2. Instalar dependências

**Ubuntu/Debian:**
```bash
sudo apt update
sudo apt install -y tftpd-hpa unrar xmllint
```

**CentOS/RHEL:**
```bash
sudo yum install -y tftp-server xinetd unrar libxml2
```

**Arch Linux:**
```bash
sudo pacman -S tftp-hpa unrar libxml2
```

---

## 🚀 Uso Rápido

### Setup Completo do Zero

```bash
# 1. Instalar servidor TFTP
sudo ./setup_tftp.sh

# 2. Verificar instalação
./monitor_tftp.sh --health

# 3. Extrair firmware
sudo ./update_firmware.sh --extract

# 4. Configurar primeiro telefone
./configure_phone.sh

# 5. Monitorar em tempo real
./monitor_tftp.sh
```

### Workflow Típico

```bash
# Adicionar novo telefone
./configure_phone.sh -m 00:11:22:33:44:55 -s 192.168.1.10 -e 1001 -u ramal1001 -P senha

# Verificar configuração criada
./manage_phones.sh --details 001122334455

# Ver todos os telefones
./manage_phones.sh

# Resetar o telefone físico e monitorar
./monitor_tftp.sh --realtime
```

### Atualização em Massa

```bash
# Alterar servidor SIP de todos os telefones
./manage_phones.sh --bulk-update
# Escolha: 1. Atualizar servidor SIP
# Digite o novo IP: 192.168.1.20

# Forçar atualização de firmware
./manage_phones.sh --bulk-update
# Escolha: 2. Atualizar versão de firmware

# Validar mudanças
./manage_phones.sh --validate
```

---

## 📚 Guia Detalhado

### Configurando Primeiro Telefone

**Passo a passo:**

1. **Obter informações necessárias:**
   - MAC Address do telefone (na etiqueta)
   - IP do servidor SIP/PBX
   - Ramal e credenciais SIP

2. **Executar configuração:**
   ```bash
   ./configure_phone.sh
   ```

3. **Preencher informações interativamente:**
   - MAC: `00:11:22:33:44:55`
   - Servidor SIP: `192.168.1.100`
   - Porta: `5060` (Enter para padrão)
   - Ramal: `2001`
   - Usuário SIP: `ramal2001`
   - Senha: `senha123`

4. **Verificar arquivo criado:**
   ```bash
   ls -l /srv/tftp/SEP001122334455.cnf.xml
   ```

5. **Resetar telefone:**
   - Desconectar cabo de rede
   - Segurar `#` e reconectar
   - Quando luzes piscarem: `123456789*0#`

6. **Monitorar atualização:**
   ```bash
   ./monitor_tftp.sh --realtime
   ```

### Troubleshooting com os Scripts

**Problema: Telefone não baixa arquivos**

```bash
# 1. Verificar saúde do servidor
./monitor_tftp.sh --health

# 2. Verificar firmware
./update_firmware.sh --verify

# 3. Ajustar permissões
sudo ./update_firmware.sh --fix-perms

# 4. Ver logs
./monitor_tftp.sh --logs 50
```

**Problema: Configuração incorreta**

```bash
# 1. Ver detalhes do telefone
./manage_phones.sh --details 001122334455

# 2. Validar configuração
./manage_phones.sh --validate

# 3. Remover e recriar
./manage_phones.sh --remove 001122334455
./configure_phone.sh
```

**Problema: Múltiplos telefones com erro**

```bash
# 1. Validar todos
./manage_phones.sh --validate

# 2. Ver estatísticas
./monitor_tftp.sh --stats

# 3. Exportar backup
./manage_phones.sh --export

# 4. Atualizar em lote
./manage_phones.sh --bulk-update
```

### Manutenção Regular

**Diária:**
```bash
# Verificar saúde
./monitor_tftp.sh --health

# Ver estatísticas
./monitor_tftp.sh --stats
```

**Semanal:**
```bash
# Backup de configurações
./manage_phones.sh --export

# Validar configurações
./manage_phones.sh --validate

# Verificar firmware
./update_firmware.sh --verify
```

**Mensal:**
```bash
# Backup completo do firmware
./update_firmware.sh --backup

# Listar todos os telefones
./manage_phones.sh --list

# Health check completo
./monitor_tftp.sh --health
```

---

## 🔍 Dicas e Truques

### 1. Aliases Úteis

Adicione ao seu `~/.bashrc`:

```bash
alias tftp-status='cd /path/to/scripts && ./monitor_tftp.sh --health'
alias tftp-watch='cd /path/to/scripts && ./monitor_tftp.sh --dashboard'
alias phones-list='cd /path/to/scripts && ./manage_phones.sh --list'
alias phone-add='cd /path/to/scripts && ./configure_phone.sh'
```

### 2. Configuração Rápida

Crie um arquivo `phone_template.conf`:

```bash
SIP_SERVER="192.168.1.100"
SIP_PORT="5060"
NTP_SERVER="pool.ntp.org"
TIMEZONE="BRT"
```

### 3. Monitoramento Contínuo

Use `screen` ou `tmux` para manter o monitor rodando:

```bash
screen -S tftp-monitor
./monitor_tftp.sh --dashboard
# Pressione Ctrl+A, D para detach
# screen -r tftp-monitor para retornar
```

### 4. Backup Automático

Crie um cronjob para backup diário:

```bash
# Editar crontab
crontab -e

# Adicionar linha (backup às 2h da manhã)
0 2 * * * cd /path/to/scripts && ./manage_phones.sh --export
```

---

## 📖 Referências

- [Guia de Instalação TFTP no Linux](../TFTP_LINUX_GUIDE.md)
- [Cisco 7942G Documentation](https://www.cisco.com/c/en/us/support/collaboration-endpoints/unified-ip-phone-7942g/model.html)
- [SIP Configuration Guide](https://www.cisco.com/c/en/us/td/docs/voice_ip_comm/cuipph/all_models/sip/7_x/english/administration/guide/SIP_AG_7x.html)

---

## 🐛 Solução de Problemas

### Erro: "Permission denied"

```bash
# Tornar executável
chmod +x script.sh

# Ou executar com sudo
sudo ./script.sh
```

### Erro: "TFTP service not found"

```bash
# Executar setup
sudo ./setup_tftp.sh
```

### Erro: "unrar not found"

```bash
# Ubuntu/Debian
sudo apt install unrar

# CentOS/RHEL
sudo yum install unrar
```

### Erro: "xmllint not found"

```bash
# Ubuntu/Debian
sudo apt install libxml2-utils

# CentOS/RHEL
sudo yum install libxml2
```

---

## 📝 Notas

- Todos os scripts incluem sistema de ajuda: `./script.sh --help`
- Logs são armazenados em: `/var/log/` ou via `journalctl`
- Configurações ficam em: `/srv/tftp/`
- Backups são salvos em: `./backup_*` ou `/srv/tftp/backup/`

---

**Última atualização:** Novembro 2024
