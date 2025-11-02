#!/bin/bash

################################################################################
# Script de Atualização de Firmware Cisco 7942G SIP
# Gerencia a distribuição e atualização de firmware via TFTP
################################################################################

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variáveis
TFTP_DIR="/srv/tftp"
FIRMWARE_VERSION="8.5.4"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

# Função para imprimir mensagens
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Verificar se está rodando como root ou com sudo
check_permissions() {
    if [ ! -w "$TFTP_DIR" ]; then
        print_warning "Permissões insuficientes. Tentando com sudo..."
        return 1
    fi
    return 0
}

# Função para extrair firmware
extract_firmware() {
    print_info "Procurando arquivo firmware.rar..."

    if [ ! -f "$REPO_DIR/firmware.rar" ]; then
        print_error "Arquivo firmware.rar não encontrado em $REPO_DIR"
        return 1
    fi

    # Verificar se unrar está instalado
    if ! command -v unrar &> /dev/null; then
        print_error "unrar não está instalado"
        print_info "Instale com: sudo apt install unrar (Ubuntu/Debian)"
        return 1
    fi

    print_info "Extraindo firmware para $TFTP_DIR..."

    # Criar diretório temporário
    TEMP_DIR=$(mktemp -d)
    cd "$TEMP_DIR"

    # Extrair firmware
    unrar x "$REPO_DIR/firmware.rar"

    if [ $? -ne 0 ]; then
        print_error "Falha ao extrair firmware"
        rm -rf "$TEMP_DIR"
        return 1
    fi

    # Copiar arquivos para TFTP
    print_info "Copiando arquivos para $TFTP_DIR..."

    if check_permissions; then
        cp -r ./* "$TFTP_DIR/"
    else
        sudo cp -r ./* "$TFTP_DIR/"
    fi

    # Limpar temporário
    cd - > /dev/null
    rm -rf "$TEMP_DIR"

    print_success "Firmware extraído com sucesso"
    return 0
}

# Função para verificar arquivos de firmware
verify_firmware() {
    print_info "Verificando arquivos de firmware..."

    # Lista de arquivos essenciais do firmware 8.5.4
    local required_files=(
        "SIP42.8-5-4S.loads"
        "apps42.8-5-4TH1-6.sbn"
        "cvm42sip.8-5-4TH1-6.sbn"
        "cnu42.8-5-4TH1-6.sbn"
        "dsp42.8-5-4TH1-6.sbn"
        "jar42sip.8-5-4TH1-6.sbn"
        "term42.default.loads"
    )

    local missing_files=0

    for file in "${required_files[@]}"; do
        if [ -f "$TFTP_DIR/$file" ]; then
            print_success "✓ $file"
        else
            print_error "✗ $file - FALTANDO"
            ((missing_files++))
        fi
    done

    if [ $missing_files -eq 0 ]; then
        print_success "Todos os arquivos de firmware estão presentes"
        return 0
    else
        print_error "$missing_files arquivo(s) faltando"
        return 1
    fi
}

# Função para listar arquivos no TFTP
list_firmware_files() {
    print_info "Arquivos de firmware no servidor TFTP:"
    echo ""

    if [ -d "$TFTP_DIR" ]; then
        ls -lh "$TFTP_DIR"/*.sbn "$TFTP_DIR"/*.loads 2>/dev/null | awk '{print "  " $9 " - " $5}'
        echo ""
        print_info "Total de arquivos: $(ls -1 "$TFTP_DIR"/*.sbn "$TFTP_DIR"/*.loads 2>/dev/null | wc -l)"
    else
        print_error "Diretório TFTP não encontrado: $TFTP_DIR"
        return 1
    fi
}

# Função para ajustar permissões
fix_permissions() {
    print_info "Ajustando permissões dos arquivos..."

    if check_permissions; then
        chown -R tftp:tftp "$TFTP_DIR" 2>/dev/null || true
        find "$TFTP_DIR" -type f -exec chmod 644 {} \;
        find "$TFTP_DIR" -type d -exec chmod 755 {} \;
    else
        sudo chown -R tftp:tftp "$TFTP_DIR" 2>/dev/null || true
        sudo find "$TFTP_DIR" -type f -exec chmod 644 {} \;
        sudo find "$TFTP_DIR" -type d -exec chmod 755 {} \;
    fi

    print_success "Permissões ajustadas"
}

# Função para criar arquivo XMLDefault.cnf.xml
create_xml_default() {
    local xml_file="$TFTP_DIR/XMLDefault.cnf.xml"

    print_info "Criando XMLDefault.cnf.xml..."

    cat > "$xml_file" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<Default>
    <loadInformation>SIP42.8-5-4S</loadInformation>
    <callManagerGroup>
        <members>
            <member priority="0">
                <callManager>
                    <ports>
                        <ethernetPhonePort>2000</ethernetPhonePort>
                        <sipPort>5060</sipPort>
                    </ports>
                </callManager>
            </member>
        </members>
    </callManagerGroup>
</Default>
EOF

    if check_permissions; then
        chown tftp:tftp "$xml_file" 2>/dev/null || true
        chmod 644 "$xml_file"
    else
        sudo chown tftp:tftp "$xml_file" 2>/dev/null || true
        sudo chmod 644 "$xml_file"
    fi

    print_success "XMLDefault.cnf.xml criado"
}

# Função para monitorar downloads do TFTP
monitor_tftp() {
    print_info "Monitorando servidor TFTP (Pressione Ctrl+C para sair)..."
    echo ""

    # Detectar qual serviço TFTP está rodando
    if systemctl is-active --quiet tftpd-hpa; then
        SERVICE="tftpd-hpa"
    elif systemctl is-active --quiet atftpd; then
        SERVICE="atftpd"
    elif systemctl is-active --quiet xinetd; then
        SERVICE="xinetd"
    else
        print_error "Nenhum serviço TFTP detectado rodando"
        return 1
    fi

    print_info "Serviço: $SERVICE"
    journalctl -u "$SERVICE" -f
}

# Função para forçar atualização de um telefone específico
force_update_phone() {
    local mac=$1

    if [ -z "$mac" ]; then
        read -p "Digite o MAC address do telefone (sem separadores): " mac
    fi

    # Limpar MAC
    mac=$(echo "$mac" | tr -d ':-.' | tr '[:lower:]' '[:upper:]')

    if [[ ! "$mac" =~ ^[0-9A-F]{12}$ ]]; then
        print_error "MAC address inválido"
        return 1
    fi

    local config_file="$TFTP_DIR/SEP${mac}.cnf.xml"

    if [ ! -f "$config_file" ]; then
        print_error "Arquivo de configuração não encontrado: SEP${mac}.cnf.xml"
        print_info "Execute primeiro: ./configure_phone.sh"
        return 1
    fi

    print_info "Verificando configuração para SEP${mac}..."

    # Atualizar loadInformation no arquivo de configuração
    if grep -q "<loadInformation>" "$config_file"; then
        if check_permissions; then
            sed -i 's|<loadInformation>.*</loadInformation>|<loadInformation>SIP42.8-5-4S</loadInformation>|g' "$config_file"
        else
            sudo sed -i 's|<loadInformation>.*</loadInformation>|<loadInformation>SIP42.8-5-4S</loadInformation>|g' "$config_file"
        fi
        print_success "Configuração atualizada para firmware $FIRMWARE_VERSION"
    fi

    echo ""
    print_info "Instruções para atualizar o telefone:"
    echo "  1. Pressione o botão de configuração no telefone"
    echo "  2. Navegue até: Settings > Device Administration"
    echo "  3. Selecione 'Apply Config' ou simplesmente reinicie o telefone"
    echo ""
    print_warning "O telefone irá baixar o firmware e reiniciar automaticamente"
    print_info "Monitore o processo com: $0 --monitor"
}

# Função para backup do firmware atual
backup_firmware() {
    local backup_dir="$REPO_DIR/backup_firmware_$(date +%Y%m%d_%H%M%S)"

    print_info "Criando backup do firmware atual..."

    mkdir -p "$backup_dir"

    # Copiar arquivos de firmware
    cp "$TFTP_DIR"/*.sbn "$backup_dir/" 2>/dev/null || true
    cp "$TFTP_DIR"/*.loads "$backup_dir/" 2>/dev/null || true
    cp "$TFTP_DIR"/*.xml "$backup_dir/" 2>/dev/null || true

    if [ "$(ls -A "$backup_dir")" ]; then
        print_success "Backup criado em: $backup_dir"
        return 0
    else
        print_error "Nenhum arquivo para backup"
        rmdir "$backup_dir"
        return 1
    fi
}

# Função para exibir status
show_status() {
    echo ""
    echo "================================================================================"
    echo "  Status do Servidor de Firmware Cisco 7942G"
    echo "================================================================================"
    echo ""

    # Verificar serviço TFTP
    if systemctl is-active --quiet tftpd-hpa; then
        print_success "Serviço TFTP: Rodando (tftpd-hpa)"
    elif systemctl is-active --quiet atftpd; then
        print_success "Serviço TFTP: Rodando (atftpd)"
    elif systemctl is-active --quiet xinetd; then
        print_success "Serviço TFTP: Rodando (xinetd/tftp)"
    else
        print_error "Serviço TFTP: Parado"
    fi

    # IP do servidor
    local server_ip=$(hostname -I | awk '{print $1}')
    print_info "IP do Servidor: $server_ip"

    # Verificar firmware
    echo ""
    verify_firmware

    # Listar configurações de telefones
    echo ""
    print_info "Telefones configurados:"
    local phone_count=$(ls -1 "$TFTP_DIR"/SEP*.cnf.xml 2>/dev/null | wc -l)
    if [ "$phone_count" -gt 0 ]; then
        ls -1 "$TFTP_DIR"/SEP*.cnf.xml 2>/dev/null | xargs -n 1 basename | while read file; do
            echo "  - $file"
        done
        echo ""
        print_info "Total: $phone_count telefone(s)"
    else
        print_warning "Nenhum telefone configurado"
    fi

    echo ""
    echo "================================================================================"
}

# Função para exibir ajuda
show_help() {
    echo "Uso: $0 [opção]"
    echo ""
    echo "Opções:"
    echo "  --extract        Extrair firmware do arquivo .rar"
    echo "  --verify         Verificar integridade dos arquivos de firmware"
    echo "  --list           Listar arquivos de firmware no TFTP"
    echo "  --fix-perms      Ajustar permissões dos arquivos"
    echo "  --update MAC     Forçar atualização de um telefone específico"
    echo "  --monitor        Monitorar transferências TFTP em tempo real"
    echo "  --backup         Criar backup do firmware atual"
    echo "  --status         Exibir status do servidor e firmware"
    echo "  --create-xml     Criar XMLDefault.cnf.xml"
    echo "  --help           Exibir esta ajuda"
    echo ""
    echo "Exemplos:"
    echo "  $0 --extract              # Extrair e instalar firmware"
    echo "  $0 --verify               # Verificar arquivos"
    echo "  $0 --update 001122334455  # Atualizar telefone específico"
    echo "  $0 --monitor              # Monitorar TFTP"
    echo ""
}

# Função principal
main() {
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi

    case "$1" in
        --extract)
            extract_firmware
            fix_permissions
            create_xml_default
            verify_firmware
            ;;
        --verify)
            verify_firmware
            ;;
        --list)
            list_firmware_files
            ;;
        --fix-perms)
            fix_permissions
            ;;
        --update)
            force_update_phone "$2"
            ;;
        --monitor)
            monitor_tftp
            ;;
        --backup)
            backup_firmware
            ;;
        --status)
            show_status
            ;;
        --create-xml)
            create_xml_default
            ;;
        --help|-h)
            show_help
            ;;
        *)
            print_error "Opção inválida: $1"
            show_help
            exit 1
            ;;
    esac
}

# Executar
main "$@"
