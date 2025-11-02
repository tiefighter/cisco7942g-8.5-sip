#!/bin/bash

################################################################################
# Script de Configuração de Telefones Cisco 7942G SIP
# Gera arquivos de configuração SEP*.cnf.xml personalizados
################################################################################

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variáveis padrão
TFTP_DIR="/srv/tftp"
CONFIG_TEMPLATE=""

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

# Função para validar endereço MAC
validate_mac() {
    local mac=$1
    # Remove separadores comuns
    mac=$(echo "$mac" | tr -d ':-.' | tr '[:lower:]' '[:upper:]')

    if [[ ! "$mac" =~ ^[0-9A-F]{12}$ ]]; then
        return 1
    fi
    echo "$mac"
    return 0
}

# Função para validar IP
validate_ip() {
    local ip=$1
    if [[ $ip =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        return 0
    fi
    return 1
}

# Função para coletar informações interativamente
interactive_mode() {
    echo ""
    echo "================================================================================"
    echo "  Configuração de Telefone Cisco 7942G SIP - Modo Interativo"
    echo "================================================================================"
    echo ""

    # Coletar MAC Address
    while true; do
        read -p "Endereço MAC do telefone (formato: 00:11:22:33:44:55 ou 001122334455): " MAC_ADDRESS
        MAC_CLEAN=$(validate_mac "$MAC_ADDRESS")
        if [ $? -eq 0 ]; then
            break
        else
            print_error "Endereço MAC inválido. Use formato: 00:11:22:33:44:55"
        fi
    done

    # Coletar informações do SIP Server
    while true; do
        read -p "IP do Servidor SIP/Proxy: " SIP_SERVER
        if validate_ip "$SIP_SERVER"; then
            break
        else
            print_error "Endereço IP inválido"
        fi
    done

    read -p "Porta do Servidor SIP [5060]: " SIP_PORT
    SIP_PORT=${SIP_PORT:-5060}

    # Informações da Linha 1
    echo ""
    print_info "Configuração da Linha 1"
    read -p "Nome de exibição [Cisco 7942G]: " DISPLAY_NAME_1
    DISPLAY_NAME_1=${DISPLAY_NAME_1:-"Cisco 7942G"}

    read -p "Número/Ramal da Linha 1: " EXTENSION_1

    read -p "Nome de usuário SIP (authName): " AUTH_NAME_1

    read -p "Senha SIP (authPassword): " AUTH_PASS_1

    # Informações da Linha 2 (opcional)
    echo ""
    read -p "Configurar Linha 2? (s/N): " CONFIG_LINE2
    if [[ "$CONFIG_LINE2" =~ ^[Ss]$ ]]; then
        read -p "Nome de exibição da Linha 2: " DISPLAY_NAME_2
        read -p "Número/Ramal da Linha 2: " EXTENSION_2
        read -p "Nome de usuário SIP da Linha 2: " AUTH_NAME_2
        read -p "Senha SIP da Linha 2: " AUTH_PASS_2
    fi

    # Configurações adicionais
    echo ""
    read -p "Servidor NTP [pool.ntp.org]: " NTP_SERVER
    NTP_SERVER=${NTP_SERVER:-"pool.ntp.org"}

    read -p "Timezone [BRT (UTC-3)]: " TIMEZONE
    TIMEZONE=${TIMEZONE:-"BRT"}

    # Servidor TFTP
    read -p "IP do Servidor TFTP [auto-detectar]: " TFTP_SERVER
    if [ -z "$TFTP_SERVER" ]; then
        TFTP_SERVER=$(hostname -I | awk '{print $1}')
        print_info "Usando IP detectado: $TFTP_SERVER"
    fi
}

# Função para gerar arquivo de configuração
generate_config() {
    local filename="SEP${MAC_CLEAN}.cnf.xml"
    local filepath="$TFTP_DIR/$filename"

    print_info "Gerando arquivo de configuração: $filename"

    cat > "$filepath" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<device>
    <devicePool>
        <dateTimeSetting>
            <dateTemplate>D/M/Y</dateTemplate>
            <timeZone>${TIMEZONE}</timeZone>
            <ntps>
                <ntp>
                    <name>${NTP_SERVER}</name>
                    <ntpMode>Unicast</ntpMode>
                </ntp>
            </ntps>
        </dateTimeSetting>
    </devicePool>

    <versionStamp>1234567890-00000000-0000-0000-0000-000000000000</versionStamp>

    <loadInformation>SIP42.8-5-4S</loadInformation>

    <deviceSecurityMode>1</deviceSecurityMode>

    <sshUserId>cisco</sshUserId>
    <sshPassword>cisco</sshPassword>

    <devicePool>
        <callManagerGroup>
            <members>
                <member priority="0">
                    <callManager>
                        <ports>
                            <ethernetPhonePort>2000</ethernetPhonePort>
                            <sipPort>${SIP_PORT}</sipPort>
                            <securedSipPort>5061</securedSipPort>
                        </ports>
                        <processNodeName>${SIP_SERVER}</processNodeName>
                    </callManager>
                </member>
            </members>
        </callManagerGroup>
    </devicePool>

    <sipProfile>
        <sipProxies>
            <registerWithProxy>true</registerWithProxy>
            <outboundProxy>${SIP_SERVER}</outboundProxy>
            <outboundProxyPort>${SIP_PORT}</outboundProxyPort>
        </sipProxies>
        <sipCallFeatures>
            <cnfJoinEnabled>true</cnfJoinEnabled>
            <callForwardURI>x-cisco-serviceuri-cfwdall</callForwardURI>
            <callPickupURI>x-cisco-serviceuri-pickup</callPickupURI>
            <callPickupListURI>x-cisco-serviceuri-opickup</callPickupListURI>
            <callPickupGroupURI>x-cisco-serviceuri-gpickup</callPickupGroupURI>
            <meetMeServiceURI>x-cisco-serviceuri-meetme</meetMeServiceURI>
            <abbreviatedDialURI>x-cisco-serviceuri-abbrdial</abbreviatedDialURI>
            <rfc2543Hold>false</rfc2543Hold>
            <callHoldRingback>2</callHoldRingback>
            <localCfwdEnable>true</localCfwdEnable>
            <semiAttendedTransfer>true</semiAttendedTransfer>
            <anonymousCallBlock>2</anonymousCallBlock>
            <callerIdBlocking>2</callerIdBlocking>
            <remoteCcEnable>true</remoteCcEnable>
            <retainForwardInformation>false</retainForwardInformation>
        </sipCallFeatures>
        <sipStack>
            <sipInviteRetx>6</sipInviteRetx>
            <sipRetx>10</sipRetx>
            <timerInviteExpires>180</timerInviteExpires>
            <timerRegisterExpires>3600</timerRegisterExpires>
            <timerRegisterDelta>5</timerRegisterDelta>
            <timerKeepAliveExpires>120</timerKeepAliveExpires>
            <timerSubscribeExpires>120</timerSubscribeExpires>
            <timerSubscribeDelta>5</timerSubscribeDelta>
            <timerT1>500</timerT1>
            <timerT2>4000</timerT2>
            <maxRedirects>70</maxRedirects>
            <remotePartyID>true</remotePartyID>
            <userInfo>None</userInfo>
        </sipStack>
        <autoAnswerTimer>1</autoAnswerTimer>
        <autoAnswerAltBehavior>false</autoAnswerAltBehavior>
        <autoAnswerOverride>true</autoAnswerOverride>
        <transferOnhookEnabled>false</transferOnhookEnabled>
        <enableVad>false</enableVad>
        <preferredCodec>g711ulaw</preferredCodec>
        <dtmfAvtPayload>101</dtmfAvtPayload>
        <dtmfDbLevel>3</dtmfDbLevel>
        <dtmfOutofBand>avt</dtmfOutofBand>
        <alwaysUsePrimeLine>false</alwaysUsePrimeLine>
        <alwaysUsePrimeLineVoiceMail>false</alwaysUsePrimeLineVoiceMail>
        <kpml>3</kpml>
        <natEnabled>false</natEnabled>
        <natAddress></natAddress>
        <phoneLabel>${DISPLAY_NAME_1}</phoneLabel>
        <stutterMsgWaiting>0</stutterMsgWaiting>
        <callStats>false</callStats>
        <silentPeriodBetweenCallWaitingBursts>10</silentPeriodBetweenCallWaitingBursts>
        <disableLocalSpeedDialConfig>false</disableLocalSpeedDialConfig>
        <startMediaPort>16384</startMediaPort>
        <stopMediaPort>32766</stopMediaPort>
        <sipLines>
            <line button="1">
                <featureID>9</featureID>
                <featureLabel>${DISPLAY_NAME_1}</featureLabel>
                <proxy>USECALLMANAGER</proxy>
                <port>${SIP_PORT}</port>
                <name>${EXTENSION_1}</name>
                <displayName>${DISPLAY_NAME_1}</displayName>
                <autoAnswer>
                    <autoAnswerEnabled>2</autoAnswerEnabled>
                </autoAnswer>
                <callWaiting>3</callWaiting>
                <authName>${AUTH_NAME_1}</authName>
                <authPassword>${AUTH_PASS_1}</authPassword>
                <sharedLine>false</sharedLine>
                <messageWaitingLampPolicy>1</messageWaitingLampPolicy>
                <messageWaitingAMWI>1</messageWaitingAMWI>
                <messagesNumber>*97</messagesNumber>
                <ringSettingIdle>4</ringSettingIdle>
                <ringSettingActive>5</ringSettingActive>
                <contact>${EXTENSION_1}</contact>
                <forwardCallInfoDisplay>
                    <callerName>true</callerName>
                    <callerNumber>true</callerNumber>
                    <redirectedNumber>false</redirectedNumber>
                    <dialedNumber>true</dialedNumber>
                </forwardCallInfoDisplay>
                <maxNumCalls>4</maxNumCalls>
                <busyTrigger>2</busyTrigger>
            </line>
EOF

    # Adicionar Linha 2 se configurada
    if [[ -n "$EXTENSION_2" ]]; then
        cat >> "$filepath" << EOF
            <line button="2">
                <featureID>9</featureID>
                <featureLabel>${DISPLAY_NAME_2}</featureLabel>
                <proxy>USECALLMANAGER</proxy>
                <port>${SIP_PORT}</port>
                <name>${EXTENSION_2}</name>
                <displayName>${DISPLAY_NAME_2}</displayName>
                <autoAnswer>
                    <autoAnswerEnabled>2</autoAnswerEnabled>
                </autoAnswer>
                <callWaiting>3</callWaiting>
                <authName>${AUTH_NAME_2}</authName>
                <authPassword>${AUTH_PASS_2}</authPassword>
                <sharedLine>false</sharedLine>
                <messageWaitingLampPolicy>1</messageWaitingLampPolicy>
                <messageWaitingAMWI>1</messageWaitingAMWI>
                <messagesNumber>*97</messagesNumber>
                <ringSettingIdle>4</ringSettingIdle>
                <ringSettingActive>5</ringSettingActive>
                <contact>${EXTENSION_2}</contact>
                <maxNumCalls>4</maxNumCalls>
                <busyTrigger>2</busyTrigger>
            </line>
EOF
    fi

    cat >> "$filepath" << EOF
        </sipLines>
    </sipProfile>

    <commonProfile>
        <phonePassword></phonePassword>
        <backgroundImageAccess>true</backgroundImageAccess>
        <callLogBlfEnabled>2</callLogBlfEnabled>
    </commonProfile>

    <vendorConfig>
        <disableSpeaker>false</disableSpeaker>
        <disableSpeakerAndHeadset>false</disableSpeakerAndHeadset>
        <pcPort>0</pcPort>
        <settingsAccess>1</settingsAccess>
        <garp>0</garp>
        <voiceVlanAccess>0</voiceVlanAccess>
        <videoCapability>0</videoCapability>
        <autoSelectLineEnable>0</autoSelectLineEnable>
        <webAccess>0</webAccess>
        <daysDisplayNotActive>1,2,3,4,5,6,7</daysDisplayNotActive>
        <displayOnTime>08:00</displayOnTime>
        <displayOnDuration>10:00</displayOnDuration>
        <displayIdleTimeout>00:30</displayIdleTimeout>
        <spanToPCPort>1</spanToPCPort>
        <loggingDisplay>1</loggingDisplay>
        <loadServer>${TFTP_SERVER}</loadServer>
    </vendorConfig>

    <userLocale>
        <name>Portuguese_Brazil</name>
        <langCode>pt_BR</langCode>
    </userLocale>

    <networkLocale>Brazil</networkLocale>
    <networkLocaleInfo>
        <name>Brazil</name>
        <version>1.0.0.0-1</version>
    </networkLocaleInfo>

    <deviceSecurityMode>1</deviceSecurityMode>
    <idleTimeout>0</idleTimeout>
    <authenticationURL></authenticationURL>
    <directoryURL></directoryURL>
    <idleURL></idleURL>
    <informationURL></informationURL>
    <messagesURL></messagesURL>
    <proxyServerURL></proxyServerURL>
    <servicesURL></servicesURL>
</device>
EOF

    # Ajustar permissões
    if [ -f "$filepath" ]; then
        chown tftp:tftp "$filepath" 2>/dev/null || true
        chmod 644 "$filepath"
        print_success "Arquivo criado: $filepath"
        return 0
    else
        print_error "Falha ao criar arquivo de configuração"
        return 1
    fi
}

# Função para exibir resumo
show_summary() {
    echo ""
    echo "================================================================================"
    print_success "Configuração gerada com sucesso!"
    echo "================================================================================"
    echo ""
    echo -e "${BLUE}Informações do Telefone:${NC}"
    echo "  - MAC Address: $MAC_CLEAN"
    echo "  - Arquivo: SEP${MAC_CLEAN}.cnf.xml"
    echo "  - Local: $TFTP_DIR/SEP${MAC_CLEAN}.cnf.xml"
    echo ""
    echo -e "${BLUE}Configurações SIP:${NC}"
    echo "  - Servidor: $SIP_SERVER:$SIP_PORT"
    echo "  - Linha 1: $EXTENSION_1 ($DISPLAY_NAME_1)"
    if [[ -n "$EXTENSION_2" ]]; then
        echo "  - Linha 2: $EXTENSION_2 ($DISPLAY_NAME_2)"
    fi
    echo ""
    echo -e "${BLUE}Próximos passos:${NC}"
    echo "  1. Verifique se o servidor TFTP está rodando"
    echo "  2. Configure o telefone para usar o servidor TFTP: $TFTP_SERVER"
    echo "  3. Resetar o telefone para aplicar as configurações"
    echo ""
    echo -e "${YELLOW}Para resetar o telefone Cisco 7942G:${NC}"
    echo "  1. Desconecte o cabo de rede"
    echo "  2. Pressione e segure # enquanto reconecta o cabo"
    echo "  3. Continue segurando até todas as luzes piscarem"
    echo "  4. Pressione: 123456789*0#"
    echo ""
    echo "================================================================================"
}

# Função para exibir ajuda
show_help() {
    echo "Uso: $0 [opções]"
    echo ""
    echo "Opções:"
    echo "  -m MAC    Endereço MAC do telefone"
    echo "  -s IP     IP do servidor SIP"
    echo "  -p PORT   Porta SIP (padrão: 5060)"
    echo "  -e EXT    Número/Ramal"
    echo "  -u USER   Nome de usuário SIP"
    echo "  -P PASS   Senha SIP"
    echo "  -n NAME   Nome de exibição"
    echo "  -t IP     IP do servidor TFTP"
    echo "  -d DIR    Diretório TFTP (padrão: /srv/tftp)"
    echo "  -h        Exibir esta ajuda"
    echo ""
    echo "Exemplo:"
    echo "  $0 -m 00:11:22:33:44:55 -s 192.168.1.10 -e 1001 -u ramal1001 -P senha123"
    echo ""
    echo "Se nenhuma opção for fornecida, o modo interativo será iniciado."
}

# Função principal
main() {
    # Verificar se há argumentos
    if [ $# -eq 0 ]; then
        interactive_mode
    else
        # Parse de argumentos
        while getopts "m:s:p:e:u:P:n:t:d:h" opt; do
            case $opt in
                m) MAC_ADDRESS="$OPTARG"
                   MAC_CLEAN=$(validate_mac "$MAC_ADDRESS")
                   if [ $? -ne 0 ]; then
                       print_error "Endereço MAC inválido"
                       exit 1
                   fi
                   ;;
                s) SIP_SERVER="$OPTARG" ;;
                p) SIP_PORT="$OPTARG" ;;
                e) EXTENSION_1="$OPTARG" ;;
                u) AUTH_NAME_1="$OPTARG" ;;
                P) AUTH_PASS_1="$OPTARG" ;;
                n) DISPLAY_NAME_1="$OPTARG" ;;
                t) TFTP_SERVER="$OPTARG" ;;
                d) TFTP_DIR="$OPTARG" ;;
                h) show_help; exit 0 ;;
                *) show_help; exit 1 ;;
            esac
        done

        # Valores padrão
        SIP_PORT=${SIP_PORT:-5060}
        DISPLAY_NAME_1=${DISPLAY_NAME_1:-"Cisco 7942G"}
        NTP_SERVER=${NTP_SERVER:-"pool.ntp.org"}
        TIMEZONE=${TIMEZONE:-"BRT"}

        if [ -z "$TFTP_SERVER" ]; then
            TFTP_SERVER=$(hostname -I | awk '{print $1}')
        fi

        # Validar campos obrigatórios
        if [ -z "$MAC_CLEAN" ] || [ -z "$SIP_SERVER" ] || [ -z "$EXTENSION_1" ] || [ -z "$AUTH_NAME_1" ] || [ -z "$AUTH_PASS_1" ]; then
            print_error "Campos obrigatórios faltando!"
            show_help
            exit 1
        fi
    fi

    # Verificar se diretório TFTP existe
    if [ ! -d "$TFTP_DIR" ]; then
        print_warning "Diretório TFTP não existe: $TFTP_DIR"
        read -p "Criar diretório? (S/n): " CREATE_DIR
        if [[ ! "$CREATE_DIR" =~ ^[Nn]$ ]]; then
            sudo mkdir -p "$TFTP_DIR"
            print_success "Diretório criado"
        else
            print_error "Abortado"
            exit 1
        fi
    fi

    # Gerar configuração
    generate_config

    if [ $? -eq 0 ]; then
        show_summary
    else
        print_error "Falha ao gerar configuração"
        exit 1
    fi
}

# Executar
main "$@"
