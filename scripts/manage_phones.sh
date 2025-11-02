#!/bin/bash

################################################################################
# Script de Gerenciamento de Múltiplos Telefones Cisco 7942G
# Gerencia configurações, lista telefones e operações em lote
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
PHONES_DB="$TFTP_DIR/.phones_db.txt"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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

# Função para criar banco de dados de telefones
init_db() {
    if [ ! -f "$PHONES_DB" ]; then
        touch "$PHONES_DB"
        print_info "Banco de dados criado: $PHONES_DB"
    fi
}

# Função para adicionar telefone ao banco de dados
add_phone_to_db() {
    local mac=$1
    local extension=$2
    local name=$3
    local sip_server=$4

    init_db

    # Verificar se já existe
    if grep -q "^$mac|" "$PHONES_DB" 2>/dev/null; then
        # Atualizar entrada existente
        sed -i "/^$mac|/d" "$PHONES_DB"
    fi

    # Adicionar nova entrada
    echo "$mac|$extension|$name|$sip_server|$(date '+%Y-%m-%d %H:%M:%S')" >> "$PHONES_DB"
}

# Função para listar todos os telefones
list_phones() {
    echo ""
    echo "================================================================================"
    echo "  Telefones Cisco 7942G Configurados"
    echo "================================================================================"
    echo ""

    local count=0

    # Procurar por arquivos SEP*.cnf.xml
    if ls "$TFTP_DIR"/SEP*.cnf.xml &>/dev/null; then
        printf "%-18s %-12s %-20s %-15s\n" "MAC ADDRESS" "RAMAL" "NOME" "ÚLTIMA MOD."
        echo "--------------------------------------------------------------------------------"

        for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
            local filename=$(basename "$config_file")
            local mac=$(echo "$filename" | sed 's/SEP\(.*\)\.cnf\.xml/\1/')

            # Formatar MAC com separadores
            local mac_formatted=$(echo "$mac" | sed 's/../&:/g' | sed 's/:$//')

            # Extrair informações do arquivo XML
            local extension=$(grep -oP '<name>\K[^<]+' "$config_file" | head -1)
            local display_name=$(grep -oP '<displayName>\K[^<]+' "$config_file" | head -1)
            local last_modified=$(stat -c %y "$config_file" | cut -d' ' -f1)

            printf "%-18s %-12s %-20s %-15s\n" "$mac_formatted" "$extension" "$display_name" "$last_modified"

            ((count++))
        done

        echo "--------------------------------------------------------------------------------"
        print_info "Total: $count telefone(s)"
    else
        print_warning "Nenhum telefone configurado"
        print_info "Use: ./configure_phone.sh para adicionar telefones"
    fi

    echo "================================================================================"
    echo ""
}

# Função para exibir detalhes de um telefone específico
show_phone_details() {
    local mac=$1

    # Limpar MAC
    mac=$(echo "$mac" | tr -d ':-.' | tr '[:lower:]' '[:upper:]')

    local config_file="$TFTP_DIR/SEP${mac}.cnf.xml"

    if [ ! -f "$config_file" ]; then
        print_error "Telefone não encontrado: SEP${mac}"
        return 1
    fi

    echo ""
    echo "================================================================================"
    echo "  Detalhes do Telefone: SEP${mac}"
    echo "================================================================================"
    echo ""

    # Extrair informações
    local sip_server=$(grep -oP '<processNodeName>\K[^<]+' "$config_file" | head -1)
    local sip_port=$(grep -oP '<sipPort>\K[^<]+' "$config_file" | head -1)
    local firmware=$(grep -oP '<loadInformation>\K[^<]+' "$config_file" | head -1)

    print_info "Arquivo: $config_file"
    print_info "Firmware: $firmware"
    print_info "Servidor SIP: $sip_server:$sip_port"

    echo ""
    echo -e "${BLUE}Linhas configuradas:${NC}"

    # Extrair informações de cada linha
    local line_num=1
    while read -r line_block; do
        local extension=$(echo "$line_block" | grep -oP '<name>\K[^<]+' | head -1)
        local display_name=$(echo "$line_block" | grep -oP '<displayName>\K[^<]+' | head -1)
        local auth_name=$(echo "$line_block" | grep -oP '<authName>\K[^<]+' | head -1)

        if [ -n "$extension" ]; then
            echo "  Linha $line_num:"
            echo "    Ramal: $extension"
            echo "    Nome: $display_name"
            echo "    Usuário SIP: $auth_name"
            echo ""
            ((line_num++))
        fi
    done < <(grep -A 20 '<line button=' "$config_file")

    # Estatísticas de acesso
    echo -e "${BLUE}Atividade recente:${NC}"

    local service=$(detect_tftp_service)
    local last_access=$(journalctl -u "$service" --since "7 days ago" | grep "SEP${mac}" | tail -1 | awk '{print $1, $2, $3}')

    if [ -n "$last_access" ]; then
        print_info "Último acesso: $last_access"
    else
        print_warning "Nenhum acesso nos últimos 7 dias"
    fi

    echo ""
    echo "================================================================================"
}

# Função para detectar serviço TFTP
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

# Função para remover telefone
remove_phone() {
    local mac=$1

    # Limpar MAC
    mac=$(echo "$mac" | tr -d ':-.' | tr '[:lower:]' '[:upper:]')

    local config_file="$TFTP_DIR/SEP${mac}.cnf.xml"

    if [ ! -f "$config_file" ]; then
        print_error "Telefone não encontrado: SEP${mac}"
        return 1
    fi

    echo ""
    print_warning "Você está prestes a remover a configuração do telefone: SEP${mac}"
    read -p "Tem certeza? (s/N): " confirm

    if [[ "$confirm" =~ ^[Ss]$ ]]; then
        # Criar backup
        local backup_dir="$TFTP_DIR/backup"
        mkdir -p "$backup_dir"
        cp "$config_file" "$backup_dir/SEP${mac}.cnf.xml.backup.$(date +%Y%m%d_%H%M%S)"

        # Remover arquivo
        rm "$config_file"

        # Remover do banco de dados
        if [ -f "$PHONES_DB" ]; then
            sed -i "/^$mac|/d" "$PHONES_DB"
        fi

        print_success "Telefone removido: SEP${mac}"
        print_info "Backup salvo em: $backup_dir"
    else
        print_info "Operação cancelada"
    fi
}

# Função para exportar configurações
export_configs() {
    local export_dir="./phone_configs_export_$(date +%Y%m%d_%H%M%S)"

    print_info "Exportando configurações para: $export_dir"

    mkdir -p "$export_dir"

    # Copiar arquivos de configuração
    if ls "$TFTP_DIR"/SEP*.cnf.xml &>/dev/null; then
        cp "$TFTP_DIR"/SEP*.cnf.xml "$export_dir/"

        # Criar arquivo de inventário
        cat > "$export_dir/inventory.txt" << EOF
# Inventário de Telefones Cisco 7942G
# Gerado em: $(date)

MAC ADDRESS          RAMAL        NOME
--------------------------------------------------------------------------------
EOF

        for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
            local filename=$(basename "$config_file")
            local mac=$(echo "$filename" | sed 's/SEP\(.*\)\.cnf\.xml/\1/')
            local mac_formatted=$(echo "$mac" | sed 's/../&:/g' | sed 's/:$//')
            local extension=$(grep -oP '<name>\K[^<]+' "$config_file" | head -1)
            local display_name=$(grep -oP '<displayName>\K[^<]+' "$config_file" | head -1)

            printf "%-20s %-12s %s\n" "$mac_formatted" "$extension" "$display_name" >> "$export_dir/inventory.txt"
        done

        print_success "Configurações exportadas com sucesso"
        print_info "Localização: $export_dir"
    else
        print_error "Nenhuma configuração encontrada para exportar"
        rmdir "$export_dir"
        return 1
    fi
}

# Função para importar configurações
import_configs() {
    local import_dir=$1

    if [ -z "$import_dir" ]; then
        read -p "Digite o diretório de importação: " import_dir
    fi

    if [ ! -d "$import_dir" ]; then
        print_error "Diretório não encontrado: $import_dir"
        return 1
    fi

    print_info "Importando configurações de: $import_dir"

    local count=0

    for config_file in "$import_dir"/SEP*.cnf.xml; do
        if [ -f "$config_file" ]; then
            local filename=$(basename "$config_file")

            # Verificar se já existe
            if [ -f "$TFTP_DIR/$filename" ]; then
                print_warning "Arquivo já existe: $filename"
                read -p "Sobrescrever? (s/N): " overwrite

                if [[ ! "$overwrite" =~ ^[Ss]$ ]]; then
                    continue
                fi
            fi

            # Copiar arquivo
            cp "$config_file" "$TFTP_DIR/"
            chmod 644 "$TFTP_DIR/$filename"
            chown tftp:tftp "$TFTP_DIR/$filename" 2>/dev/null || true

            print_success "Importado: $filename"
            ((count++))
        fi
    done

    print_success "Total importado: $count arquivo(s)"
}

# Função para atualizar em lote
bulk_update() {
    print_info "Atualização em lote de telefones"
    echo ""

    if ! ls "$TFTP_DIR"/SEP*.cnf.xml &>/dev/null; then
        print_error "Nenhum telefone configurado"
        return 1
    fi

    echo "Opções de atualização em lote:"
    echo "  1. Atualizar servidor SIP"
    echo "  2. Atualizar versão de firmware"
    echo "  3. Atualizar servidor NTP"
    echo "  4. Cancelar"
    echo ""
    read -p "Escolha uma opção: " option

    case $option in
        1)
            read -p "Novo servidor SIP: " new_sip_server
            if [ -z "$new_sip_server" ]; then
                print_error "Servidor SIP não pode estar vazio"
                return 1
            fi

            for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
                sed -i "s|<processNodeName>.*</processNodeName>|<processNodeName>$new_sip_server</processNodeName>|g" "$config_file"
                sed -i "s|<outboundProxy>.*</outboundProxy>|<outboundProxy>$new_sip_server</outboundProxy>|g" "$config_file"
                print_success "Atualizado: $(basename "$config_file")"
            done
            ;;
        2)
            read -p "Nova versão de firmware [SIP42.8-5-4S]: " new_firmware
            new_firmware=${new_firmware:-"SIP42.8-5-4S"}

            for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
                sed -i "s|<loadInformation>.*</loadInformation>|<loadInformation>$new_firmware</loadInformation>|g" "$config_file"
                print_success "Atualizado: $(basename "$config_file")"
            done
            ;;
        3)
            read -p "Novo servidor NTP [pool.ntp.org]: " new_ntp
            new_ntp=${new_ntp:-"pool.ntp.org"}

            for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
                sed -i "s|<name>.*</name>|<name>$new_ntp</name>|g" "$config_file"
                print_success "Atualizado: $(basename "$config_file")"
            done
            ;;
        4)
            print_info "Operação cancelada"
            return 0
            ;;
        *)
            print_error "Opção inválida"
            return 1
            ;;
    esac

    print_success "Atualização em lote concluída"
}

# Função para validar configurações
validate_configs() {
    print_info "Validando configurações de telefones"
    echo ""

    local errors=0
    local warnings=0

    if ! ls "$TFTP_DIR"/SEP*.cnf.xml &>/dev/null; then
        print_error "Nenhum telefone configurado"
        return 1
    fi

    for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
        local filename=$(basename "$config_file")
        local mac=$(echo "$filename" | sed 's/SEP\(.*\)\.cnf\.xml/\1/')

        # Validar MAC
        if [[ ! "$mac" =~ ^[0-9A-F]{12}$ ]]; then
            print_error "$filename: MAC inválido"
            ((errors++))
            continue
        fi

        # Verificar se é XML válido
        if ! xmllint --noout "$config_file" 2>/dev/null; then
            print_error "$filename: XML inválido"
            ((errors++))
            continue
        fi

        # Verificar campos obrigatórios
        if ! grep -q "<loadInformation>" "$config_file"; then
            print_error "$filename: Faltando loadInformation"
            ((errors++))
        fi

        if ! grep -q "<processNodeName>" "$config_file"; then
            print_error "$filename: Faltando processNodeName"
            ((errors++))
        fi

        if ! grep -q "<name>" "$config_file"; then
            print_warning "$filename: Nenhuma linha configurada"
            ((warnings++))
        fi

        # Verificar permissões
        if [ ! -r "$config_file" ]; then
            print_error "$filename: Sem permissão de leitura"
            ((errors++))
        fi

        if [ $errors -eq 0 ] && [ $warnings -eq 0 ]; then
            print_success "$filename: OK"
        fi
    done

    echo ""
    echo "================================================================================"
    print_info "Validação concluída"
    print_info "Erros: $errors | Avisos: $warnings"
    echo "================================================================================"
}

# Função para pesquisar telefone
search_phone() {
    local search_term=$1

    if [ -z "$search_term" ]; then
        read -p "Digite o termo de busca (MAC, ramal ou nome): " search_term
    fi

    echo ""
    print_info "Buscando por: $search_term"
    echo ""

    local found=0

    for config_file in "$TFTP_DIR"/SEP*.cnf.xml; do
        if grep -qi "$search_term" "$config_file"; then
            local filename=$(basename "$config_file")
            local mac=$(echo "$filename" | sed 's/SEP\(.*\)\.cnf\.xml/\1/')
            local extension=$(grep -oP '<name>\K[^<]+' "$config_file" | head -1)
            local display_name=$(grep -oP '<displayName>\K[^<]+' "$config_file" | head -1)

            echo "Encontrado:"
            echo "  MAC: $mac"
            echo "  Ramal: $extension"
            echo "  Nome: $display_name"
            echo "  Arquivo: $config_file"
            echo ""

            ((found++))
        fi
    done

    if [ $found -eq 0 ]; then
        print_warning "Nenhum resultado encontrado"
    else
        print_info "Total encontrado: $found"
    fi
}

# Função de ajuda
show_help() {
    echo "Uso: $0 [opção] [argumentos]"
    echo ""
    echo "Opções:"
    echo "  --list                Listar todos os telefones configurados"
    echo "  --details MAC         Exibir detalhes de um telefone específico"
    echo "  --remove MAC          Remover configuração de um telefone"
    echo "  --export              Exportar todas as configurações"
    echo "  --import DIR          Importar configurações de um diretório"
    echo "  --bulk-update         Atualizar múltiplos telefones em lote"
    echo "  --validate            Validar todas as configurações"
    echo "  --search TERMO        Pesquisar telefone por MAC, ramal ou nome"
    echo "  --help                Exibir esta ajuda"
    echo ""
    echo "Exemplos:"
    echo "  $0 --list                      # Listar todos"
    echo "  $0 --details 001122334455      # Detalhes de um telefone"
    echo "  $0 --search 1001               # Buscar por ramal"
    echo "  $0 --bulk-update               # Atualização em lote"
    echo ""
}

# Função principal
main() {
    if [ $# -eq 0 ]; then
        list_phones
        exit 0
    fi

    case "$1" in
        --list)
            list_phones
            ;;
        --details)
            show_phone_details "$2"
            ;;
        --remove)
            remove_phone "$2"
            ;;
        --export)
            export_configs
            ;;
        --import)
            import_configs "$2"
            ;;
        --bulk-update)
            bulk_update
            ;;
        --validate)
            validate_configs
            ;;
        --search)
            search_phone "$2"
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
