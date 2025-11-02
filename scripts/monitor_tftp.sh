#!/bin/bash

################################################################################
# Script de Monitoramento do Servidor TFTP
# Monitora requisições, transferências e status do servidor
################################################################################

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Variáveis
TFTP_DIR="/srv/tftp"
LOG_FILE="/tmp/tftp_monitor.log"

# Função para imprimir mensagens
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[OK]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Detectar serviço TFTP
detect_tftp_service() {
    if systemctl is-active --quiet tftpd-hpa; then
        echo "tftpd-hpa"
    elif systemctl is-active --quiet atftpd; then
        echo "atftpd"
    elif systemctl is-active --quiet xinetd; then
        echo "xinetd"
    else
        echo "none"
    fi
}

# Exibir cabeçalho
show_header() {
    clear
    echo "================================================================================"
    echo "  Monitor do Servidor TFTP - Cisco 7942G SIP"
    echo "================================================================================"
    echo ""

    local service=$(detect_tftp_service)
    local server_ip=$(hostname -I | awk '{print $1}')

    if [ "$service" != "none" ]; then
        print_success "Serviço: $service"
    else
        print_error "Serviço TFTP não está rodando"
    fi

    print_info "Servidor: $server_ip"
    print_info "Diretório: $TFTP_DIR"
    echo ""
    echo "Pressione Ctrl+C para sair"
    echo "================================================================================"
    echo ""
}

# Monitorar logs em tempo real
monitor_realtime() {
    show_header

    local service=$(detect_tftp_service)

    if [ "$service" == "none" ]; then
        print_error "Nenhum serviço TFTP detectado"
        exit 1
    fi

    print_info "Monitorando logs em tempo real..."
    echo ""

    # Monitorar journalctl com formatação colorida
    journalctl -u "$service" -f --no-pager | while read line; do
        # Colorir diferentes tipos de mensagens
        if echo "$line" | grep -qi "error"; then
            echo -e "${RED}$line${NC}"
        elif echo "$line" | grep -qi "sent.*bytes"; then
            # Extrair informações de transferência
            if echo "$line" | grep -qE "SEP[0-9A-F]{12}"; then
                mac=$(echo "$line" | grep -oE "SEP[0-9A-F]{12}")
                echo -e "${GREEN}[$(date '+%H:%M:%S')] Transferência para $mac${NC}"
            else
                echo -e "${GREEN}$line${NC}"
            fi
        elif echo "$line" | grep -qi "request"; then
            echo -e "${CYAN}$line${NC}"
        else
            echo "$line"
        fi
    done
}

# Mostrar estatísticas
show_statistics() {
    show_header

    local service=$(detect_tftp_service)

    print_info "Estatísticas das últimas 24 horas"
    echo ""

    # Total de requisições
    local total_requests=$(journalctl -u "$service" --since "24 hours ago" | grep -c "request" || echo "0")
    print_info "Total de requisições: $total_requests"

    # Arquivos mais baixados
    print_info "Top 5 arquivos mais requisitados:"
    journalctl -u "$service" --since "24 hours ago" | grep -oE "[a-zA-Z0-9_.-]+\.(sbn|loads|xml|cnf)" | sort | uniq -c | sort -rn | head -5 | while read count file; do
        echo "  $count x $file"
    done

    echo ""

    # Telefones que conectaram
    print_info "Telefones que se conectaram:"
    journalctl -u "$service" --since "24 hours ago" | grep -oE "SEP[0-9A-F]{12}" | sort -u | while read phone; do
        local last_seen=$(journalctl -u "$service" --since "24 hours ago" | grep "$phone" | tail -1 | awk '{print $1, $2, $3}')
        echo "  - $phone (última vez: $last_seen)"
    done

    echo ""

    # Erros recentes
    local error_count=$(journalctl -u "$service" --since "24 hours ago" | grep -ci "error" || echo "0")
    if [ "$error_count" -gt 0 ]; then
        print_warning "Erros detectados: $error_count"
        print_info "Últimos 5 erros:"
        journalctl -u "$service" --since "24 hours ago" | grep -i "error" | tail -5
    else
        print_success "Nenhum erro nas últimas 24 horas"
    fi

    echo ""
    echo "================================================================================"
}

# Monitorar conexões de rede
monitor_connections() {
    show_header

    print_info "Monitorando conexões na porta 69/UDP"
    echo ""

    # Verificar se a porta está aberta
    if ! netstat -ulnp 2>/dev/null | grep -q ":69 "; then
        if ! ss -ulnp 2>/dev/null | grep -q ":69 "; then
            print_error "Porta 69 não está escutando"
            exit 1
        fi
    fi

    print_success "Porta 69/UDP está aberta e escutando"
    echo ""

    # Usar tcpdump se disponível
    if command -v tcpdump &> /dev/null; then
        print_info "Capturando pacotes TFTP (requer root)..."
        echo ""
        sudo tcpdump -i any -n port 69 -A 2>/dev/null | while read line; do
            if echo "$line" | grep -qE "IP.*69"; then
                echo -e "${CYAN}$line${NC}"
            else
                echo "$line"
            fi
        done
    else
        print_warning "tcpdump não instalado. Mostrando apenas estatísticas de conexão."
        echo ""

        while true; do
            clear
            show_header
            print_info "Conexões ativas:"
            netstat -una 2>/dev/null | grep ":69 " || ss -una 2>/dev/null | grep ":69 "
            sleep 2
        done
    fi
}

# Dashboard interativo
show_dashboard() {
    while true; do
        clear
        show_header

        local service=$(detect_tftp_service)

        # Status do serviço
        echo -e "${BLUE}Status do Serviço:${NC}"
        if [ "$service" != "none" ]; then
            systemctl status "$service" --no-pager -l | head -10
        else
            print_error "Serviço TFTP não está rodando"
        fi

        echo ""

        # Arquivos no TFTP
        echo -e "${BLUE}Arquivos de Firmware:${NC}"
        local firmware_count=$(ls -1 "$TFTP_DIR"/*.sbn 2>/dev/null | wc -l)
        local config_count=$(ls -1 "$TFTP_DIR"/SEP*.cnf.xml 2>/dev/null | wc -l)
        echo "  Arquivos de firmware: $firmware_count"
        echo "  Configurações de telefones: $config_count"

        echo ""

        # Últimas atividades
        echo -e "${BLUE}Últimas 5 Requisições:${NC}"
        journalctl -u "$service" --no-pager -n 5 --since "1 hour ago" | tail -5

        echo ""
        echo "Atualizando em 5 segundos... (Ctrl+C para sair)"

        sleep 5
    done
}

# Verificar saúde do servidor
health_check() {
    show_header

    print_info "Executando verificação de saúde do servidor TFTP"
    echo ""

    local errors=0

    # 1. Verificar se o serviço está rodando
    local service=$(detect_tftp_service)
    if [ "$service" != "none" ]; then
        print_success "Serviço TFTP está rodando: $service"
    else
        print_error "Serviço TFTP não está rodando"
        ((errors++))
    fi

    # 2. Verificar diretório TFTP
    if [ -d "$TFTP_DIR" ]; then
        print_success "Diretório TFTP existe: $TFTP_DIR"

        # Verificar permissões
        if [ -r "$TFTP_DIR" ] && [ -x "$TFTP_DIR" ]; then
            print_success "Permissões do diretório estão corretas"
        else
            print_error "Permissões incorretas no diretório TFTP"
            ((errors++))
        fi
    else
        print_error "Diretório TFTP não existe"
        ((errors++))
    fi

    # 3. Verificar porta 69
    if netstat -ulnp 2>/dev/null | grep -q ":69 " || ss -ulnp 2>/dev/null | grep -q ":69 "; then
        print_success "Porta 69/UDP está escutando"
    else
        print_error "Porta 69/UDP não está escutando"
        ((errors++))
    fi

    # 4. Verificar arquivos de firmware
    local firmware_files=$(ls -1 "$TFTP_DIR"/*.sbn 2>/dev/null | wc -l)
    if [ "$firmware_files" -gt 0 ]; then
        print_success "Arquivos de firmware encontrados: $firmware_files"
    else
        print_warning "Nenhum arquivo de firmware encontrado"
    fi

    # 5. Verificar configurações de telefones
    local config_files=$(ls -1 "$TFTP_DIR"/SEP*.cnf.xml 2>/dev/null | wc -l)
    if [ "$config_files" -gt 0 ]; then
        print_success "Configurações de telefones encontradas: $config_files"
    else
        print_warning "Nenhuma configuração de telefone encontrada"
    fi

    # 6. Verificar firewall
    if command -v ufw &> /dev/null && ufw status 2>/dev/null | grep -q "69.*ALLOW"; then
        print_success "Firewall: Porta 69 permitida (UFW)"
    elif command -v firewall-cmd &> /dev/null && firewall-cmd --list-ports 2>/dev/null | grep -q "69/udp"; then
        print_success "Firewall: Porta 69 permitida (firewalld)"
    else
        print_warning "Não foi possível verificar o firewall"
    fi

    echo ""
    echo "================================================================================"

    if [ $errors -eq 0 ]; then
        print_success "Verificação concluída: Nenhum problema encontrado"
    else
        print_error "Verificação concluída: $errors problema(s) encontrado(s)"
    fi

    echo "================================================================================"
}

# Exibir últimos logs
show_recent_logs() {
    show_header

    local service=$(detect_tftp_service)
    local lines=${1:-50}

    print_info "Últimas $lines linhas do log:"
    echo ""

    journalctl -u "$service" --no-pager -n "$lines"
}

# Função de ajuda
show_help() {
    echo "Uso: $0 [opção]"
    echo ""
    echo "Opções:"
    echo "  --realtime        Monitorar logs em tempo real (padrão)"
    echo "  --stats           Mostrar estatísticas das últimas 24 horas"
    echo "  --connections     Monitorar conexões de rede"
    echo "  --dashboard       Dashboard interativo com auto-atualização"
    echo "  --health          Verificar saúde do servidor"
    echo "  --logs [N]        Mostrar últimas N linhas do log (padrão: 50)"
    echo "  --help            Exibir esta ajuda"
    echo ""
    echo "Exemplos:"
    echo "  $0                     # Modo tempo real (padrão)"
    echo "  $0 --stats             # Ver estatísticas"
    echo "  $0 --dashboard         # Dashboard interativo"
    echo "  $0 --logs 100          # Últimas 100 linhas"
    echo ""
}

# Função principal
main() {
    case "${1:-}" in
        --realtime|"")
            monitor_realtime
            ;;
        --stats)
            show_statistics
            ;;
        --connections)
            monitor_connections
            ;;
        --dashboard)
            show_dashboard
            ;;
        --health)
            health_check
            ;;
        --logs)
            show_recent_logs "${2:-50}"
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
