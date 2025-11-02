#!/bin/bash

################################################################################
# Script de Instalação e Configuração do Servidor TFTP
# Para telefones Cisco 7942G com Firmware SIP 8.5.4
################################################################################

set -e

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variáveis
TFTP_DIR="/srv/tftp"
TFTP_USER="tftp"
SERVICE_NAME="tftpd-hpa"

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

# Verificar se está rodando como root
check_root() {
    if [ "$EUID" -ne 0 ]; then
        print_error "Este script deve ser executado como root ou com sudo"
        exit 1
    fi
}

# Detectar distribuição Linux
detect_distro() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        DISTRO=$ID
        VERSION=$VERSION_ID
    else
        print_error "Não foi possível detectar a distribuição Linux"
        exit 1
    fi
    print_info "Distribuição detectada: $DISTRO $VERSION"
}

# Instalar TFTP server
install_tftp() {
    print_info "Instalando servidor TFTP..."

    case $DISTRO in
        ubuntu|debian)
            apt update
            apt install -y tftpd-hpa
            SERVICE_NAME="tftpd-hpa"
            ;;
        centos|rhel|fedora)
            if command -v dnf &> /dev/null; then
                dnf install -y tftp-server xinetd
            else
                yum install -y tftp-server xinetd
            fi
            SERVICE_NAME="tftp"
            ;;
        arch|manjaro)
            pacman -S --noconfirm tftp-hpa
            SERVICE_NAME="tftpd-hpa"
            ;;
        *)
            print_error "Distribuição não suportada: $DISTRO"
            exit 1
            ;;
    esac

    print_success "Servidor TFTP instalado com sucesso"
}

# Criar diretório TFTP
create_tftp_directory() {
    print_info "Criando diretório TFTP: $TFTP_DIR"

    mkdir -p "$TFTP_DIR"

    # Criar usuário tftp se não existir
    if ! id "$TFTP_USER" &>/dev/null; then
        useradd -r -s /bin/false "$TFTP_USER"
        print_success "Usuário $TFTP_USER criado"
    fi

    chown -R "$TFTP_USER:$TFTP_USER" "$TFTP_DIR"
    chmod 755 "$TFTP_DIR"

    print_success "Diretório TFTP criado e configurado"
}

# Configurar serviço TFTP
configure_tftp_service() {
    print_info "Configurando serviço TFTP..."

    case $DISTRO in
        ubuntu|debian|arch|manjaro)
            # Backup do arquivo original
            if [ -f /etc/default/tftpd-hpa ]; then
                cp /etc/default/tftpd-hpa /etc/default/tftpd-hpa.backup
            fi

            cat > /etc/default/tftpd-hpa << EOF
# /etc/default/tftpd-hpa
# Configuração do servidor TFTP para Cisco 7942G

TFTP_USERNAME="$TFTP_USER"
TFTP_DIRECTORY="$TFTP_DIR"
TFTP_ADDRESS="0.0.0.0:69"
TFTP_OPTIONS="--secure --create --verbose"
EOF
            ;;
        centos|rhel|fedora)
            # Configurar xinetd para TFTP
            cat > /etc/xinetd.d/tftp << EOF
service tftp
{
    socket_type             = dgram
    protocol                = udp
    wait                    = yes
    user                    = root
    server                  = /usr/sbin/in.tftpd
    server_args             = -s $TFTP_DIR
    disable                 = no
    per_source              = 11
    cps                     = 100 2
    flags                   = IPv4
}
EOF
            SERVICE_NAME="xinetd"
            ;;
    esac

    print_success "Serviço TFTP configurado"
}

# Configurar firewall
configure_firewall() {
    print_info "Configurando firewall..."

    # Detectar qual firewall está em uso
    if command -v ufw &> /dev/null && ufw status &> /dev/null; then
        print_info "Configurando UFW..."
        ufw allow 69/udp comment 'TFTP Server'
        ufw reload
        print_success "UFW configurado"
    elif command -v firewall-cmd &> /dev/null; then
        print_info "Configurando firewalld..."
        firewall-cmd --permanent --add-service=tftp
        firewall-cmd --permanent --add-port=69/udp
        firewall-cmd --reload
        print_success "Firewalld configurado"
    elif command -v iptables &> /dev/null; then
        print_info "Configurando iptables..."
        iptables -A INPUT -p udp --dport 69 -j ACCEPT
        # Tentar salvar as regras
        if [ -d /etc/iptables ]; then
            iptables-save > /etc/iptables/rules.v4
        fi
        print_success "Iptables configurado"
    else
        print_warning "Nenhum firewall detectado. Certifique-se de que a porta 69/UDP está aberta."
    fi
}

# Iniciar e habilitar serviço
start_service() {
    print_info "Iniciando serviço TFTP..."

    systemctl enable "$SERVICE_NAME"
    systemctl restart "$SERVICE_NAME"

    # Verificar status
    if systemctl is-active --quiet "$SERVICE_NAME"; then
        print_success "Serviço TFTP iniciado com sucesso"
    else
        print_error "Falha ao iniciar o serviço TFTP"
        systemctl status "$SERVICE_NAME"
        exit 1
    fi
}

# Copiar arquivos de firmware (se existirem)
copy_firmware_files() {
    print_info "Procurando arquivos de firmware..."

    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    REPO_DIR="$(dirname "$SCRIPT_DIR")"

    # Verificar se existe firmware.rar
    if [ -f "$REPO_DIR/firmware.rar" ]; then
        print_info "Arquivo firmware.rar encontrado"

        # Verificar se unrar está instalado
        if ! command -v unrar &> /dev/null; then
            print_warning "unrar não instalado. Instalando..."
            case $DISTRO in
                ubuntu|debian)
                    apt install -y unrar
                    ;;
                centos|rhel|fedora)
                    print_warning "Instale manualmente: yum install unrar"
                    return
                    ;;
            esac
        fi

        # Extrair firmware
        print_info "Extraindo firmware para $TFTP_DIR..."
        cd "$REPO_DIR"
        unrar x -o+ firmware.rar "$TFTP_DIR/"

        # Ajustar permissões
        chown -R "$TFTP_USER:$TFTP_USER" "$TFTP_DIR"
        find "$TFTP_DIR" -type f -exec chmod 644 {} \;
        find "$TFTP_DIR" -type d -exec chmod 755 {} \;

        print_success "Firmware extraído e permissões ajustadas"
    else
        print_warning "Arquivo firmware.rar não encontrado em $REPO_DIR"
        print_info "Você precisará copiar manualmente os arquivos para $TFTP_DIR"
    fi
}

# Testar servidor
test_server() {
    print_info "Testando servidor TFTP..."

    # Instalar cliente tftp se necessário
    if ! command -v tftp &> /dev/null; then
        print_info "Instalando cliente TFTP para teste..."
        case $DISTRO in
            ubuntu|debian)
                apt install -y tftp
                ;;
            centos|rhel|fedora)
                yum install -y tftp
                ;;
        esac
    fi

    # Criar arquivo de teste
    echo "TFTP Test File" > "$TFTP_DIR/test.txt"
    chown "$TFTP_USER:$TFTP_USER" "$TFTP_DIR/test.txt"

    # Obter IP local
    LOCAL_IP=$(hostname -I | awk '{print $1}')

    print_info "IP do servidor: $LOCAL_IP"
    print_info "Diretório TFTP: $TFTP_DIR"
    print_info "Arquivos disponíveis:"
    ls -lh "$TFTP_DIR" | head -10
}

# Exibir informações finais
show_final_info() {
    echo ""
    echo "================================================================================"
    print_success "Instalação concluída com sucesso!"
    echo "================================================================================"
    echo ""
    echo -e "${BLUE}Informações do Servidor TFTP:${NC}"
    echo "  - Endereço IP: $(hostname -I | awk '{print $1}')"
    echo "  - Porta: 69 (UDP)"
    echo "  - Diretório: $TFTP_DIR"
    echo "  - Serviço: $SERVICE_NAME"
    echo ""
    echo -e "${BLUE}Comandos úteis:${NC}"
    echo "  - Ver status: systemctl status $SERVICE_NAME"
    echo "  - Ver logs: journalctl -u $SERVICE_NAME -f"
    echo "  - Reiniciar: systemctl restart $SERVICE_NAME"
    echo ""
    echo -e "${BLUE}Próximos passos:${NC}"
    echo "  1. Copie os arquivos de firmware para $TFTP_DIR"
    echo "  2. Configure os arquivos SEP*.cnf.xml para seus telefones"
    echo "  3. Configure o DHCP option 66 ou configure manualmente nos telefones"
    echo "  4. Resetar os telefones Cisco 7942G"
    echo ""
    echo -e "${YELLOW}Documentação completa: TFTP_LINUX_GUIDE.md${NC}"
    echo "================================================================================"
}

# Função principal
main() {
    echo ""
    echo "================================================================================"
    echo "  Instalação do Servidor TFTP para Cisco 7942G SIP"
    echo "================================================================================"
    echo ""

    check_root
    detect_distro
    install_tftp
    create_tftp_directory
    configure_tftp_service
    configure_firewall
    start_service
    copy_firmware_files
    test_server
    show_final_info
}

# Executar
main
