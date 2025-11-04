#!/bin/bash

# --- Configuração da Estrutura ---
# Defina o diretório base onde as pastas de trabalho serão criadas
DIR_BASE="/home/projetos"

# Estrutura: GRUPO,USUÁRIOS_SEPARADOS_POR_ESPAÇO
# (OBS: Para simplificar, estamos usando a mesma senha temporária 'mudar123' para todos,
# o ideal é forçar a troca no primeiro login com 'chage -d 0 <usuario>').
infra_config=(
    "Desenvolvimento:usuario_dev1 usuario_dev2 usuario_dev3"
    "Marketing:usuario_mkt1 usuario_mkt2"
    "Administracao:usuario_adm1"
)

# --- 1. Verificação de Permissões ---
if [ "$EUID" -ne 0 ]; then
    echo "⚠️ Este script precisa ser executado como root (ou usando sudo)."
    exit 1
fi

# --- 2. Criação do Diretório Base ---
echo "Criando diretório base: $DIR_BASE"
mkdir -p $DIR_BASE
if [ $? -eq 0 ]; then
    echo "✅ Diretório base criado com sucesso."
else
    echo "❌ Erro ao criar diretório base. Saindo."
    exit 1
fi

# --- 3. Processamento da Infraestrutura ---
for linha in "${infra_config[@]}"; do
    GRUPO=$(echo $linha | cut -d ':' -f 1)
    USUARIOS=$(echo $linha | cut -d ':' -f 2)
    DIR_GRUPO="$DIR_BASE/$GRUPO"

    echo "--------------------------------------------------"
    echo "⚙️ Processando Grupo: **$GRUPO**"

    # A. Criação do Grupo
    if ! getent group $GRUPO > /dev/null; then
        echo "   Criando grupo **$GRUPO**..."
        groupadd $GRUPO
        echo "   ✅ Grupo criado."
    else
        echo "   Grupo **$GRUPO** já existe. Pulando criação."
    fi

    # B. Criação do Diretório do Grupo e Permissões
    if [ ! -d "$DIR_GRUPO" ]; then
        echo "   Criando diretório de trabalho: **$DIR_GRUPO**"
        mkdir -p $DIR_GRUPO
        
        echo "   Definindo proprietário e grupo: **root:$GRUPO**"
        chown root:$GRUPO $DIR_GRUPO
        
        # Permissões:
        # 770 = Proprietário (root) R/W/E, Grupo (Ex: Desenvolvimento) R/W/E, Outros NENHUMA.
        echo "   Definindo permissões (chmod 770)..."
        chmod 770 $DIR_GRUPO
        
        # Configurando SUID para que arquivos/diretórios criados mantenham o GID do diretório pai.
        echo "   Definindo SGID (chmod g+s)..."
        chmod g+s $DIR_GRUPO
        echo "   ✅ Diretório configurado."
    else
        echo "   Diretório **$DIR_GRUPO** já existe. Pulando criação."
    fi

    # C. Criação dos Usuários
    echo "   Criando usuários para o grupo **$GRUPO**:"
    for USUARIO in $USUARIOS; do
        if ! id "$USUARIO" > /dev/null 2>&1; then
            echo "   -> Criando usuário **$USUARIO**..."
            # -m: cria o diretório home
            # -g: define o grupo primário (opcional, pode ser o grupo padrão do useradd)
            # -G: adiciona o usuário ao grupo de trabalho (GRUPO)
            useradd -m -G $GRUPO $USUARIO
            
            # Definindo a senha inicial (MUDAR ISSO EM AMBIENTE REAL!)
            echo "mudar123" | passwd --stdin $USUARIO > /dev/null
            
            # Força a troca de senha no primeiro login (BOA PRÁTICA!)
            chage -d 0 $USUARIO
            
            echo "   -> ✅ Usuário **$USUARIO** criado e adicionado ao grupo **$GRUPO**. (Senha temporária: mudar123)"
        else
            echo "   -> Usuário **$USUARIO** já existe. Adicionando ao grupo **$GRUPO** se necessário..."
            usermod -a -G $GRUPO $USUARIO
            echo "   -> ✅ Usuário **$USUARIO** garantido no grupo **$GRUPO**."
        fi
    done
done

echo "--------------------------------------------------"
echo "🎉 Automação concluída!"
echo "Lembre-se de verificar as permissões e informar aos usuários sobre a troca de senha."