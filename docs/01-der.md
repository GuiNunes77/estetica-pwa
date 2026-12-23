# 01 — Diagrama Entidade-Relacionamento (DER)

> **Projeto:** Agenda & Fila Assistida (PWA para Estética)  
> **Stack:** Supabase (PostgreSQL 15+), Vercel, Safari (iPhone)  
> **Atualização:** Dezembro/2026

## Objetivo

Representar todas as tabelas, chaves e relacionamentos do banco de dados, garantindo isolamento por `user_id` (RLS), agenda flexível com eventos particulares (`eh_evento_particular`), combos com preço próprio (`combo_itens`), pacotes de sessões (`pacotes` + `pacote_sessoes`) e fila assistida sem duplicação (`mensagens_fila`).

## Diagrama

```mermaid
erDiagram
    AUTH_USERS ||--o{ CLIENTES : "possui (user_id)"
    AUTH_USERS ||--o{ SERVICOS : "possui (user_id)"
    AUTH_USERS ||--o{ PACOTES : "possui (user_id)"
    AUTH_USERS ||--o{ AGENDAMENTOS : "possui (user_id)"
    AUTH_USERS ||--o{ MENSAGENS_TEMPLATES : "possui (user_id)"
    AUTH_USERS ||--o{ MENSAGENS_FILA : "possui (user_id)"

    CLIENTES ||--o{ PACOTES : "contrata (cliente_id)"
    CLIENTES ||--o{ AGENDAMENTOS : "opcional em particular (cliente_id)"
    CLIENTES ||--o{ MENSAGENS_FILA : "recebe (cliente_id)"

    SERVICOS ||--o{ COMBO_ITENS : "é_combo (combo_id)"
    SERVICOS ||--o{ COMBO_ITENS : "compõe_combo (servico_item_id)"
    SERVICOS ||--o{ PACOTES : "base_do_pacote (servico_id)"
    SERVICOS ||--o{ AGENDAMENTOS : "opcional em particular (servico_id)"
    SERVICOS ||--o{ MENSAGENS_FILA : "refere_retorno (servico_id)"

    PACOTES ||--|{ PACOTE_SESSOES : "gera_sessoes (pacote_id)"
    PACOTE_SESSOES ||--o| AGENDAMENTOS : "vincula_sessao (pacote_sessao_id)"

    AGENDAMENTOS ||--o{ MENSAGENS_FILA : "origina (origem_agendamento_id)"
    MENSAGENS_TEMPLATES ||--o{ MENSAGENS_FILA : "formata (template_id)"

    AUTH_USERS {
        uuid id PK
        text email
    }

    CLIENTES {
        uuid id PK
        uuid user_id FK
        text nome
        text telefone_e164
        date data_nascimento
        text observacoes_gerais
        boolean aceita_mensagens
        timestamptz created_at
        timestamptz updated_at
    }

    SERVICOS {
        uuid id PK
        uuid user_id FK
        text nome
        boolean eh_combo
        int preco_padrao_centavos
        int duracao_min
        int intervalo_retorno_dias
        boolean ativo
        timestamptz created_at
        timestamptz updated_at
    }

    COMBO_ITENS {
        uuid combo_id PK, FK
        uuid servico_item_id PK, FK
    }

    PACOTES {
        uuid id PK
        uuid user_id FK
        uuid cliente_id FK
        uuid servico_id FK
        int total_sessoes
        int sessoes_consumidas
        int valor_total_centavos
        text forma_pagamento
        text status
        date data_compra
        date validade_ate
        timestamptz created_at
        timestamptz updated_at
    }

    PACOTE_SESSOES {
        uuid id PK
        uuid pacote_id FK
        uuid agendamento_id FK
        int numero_sessao
        text status
        timestamptz created_at
        timestamptz updated_at
    }

    AGENDAMENTOS {
        uuid id PK
        uuid user_id FK
        boolean eh_evento_particular
        text titulo_evento
        int duracao_min
        uuid cliente_id FK
        uuid servico_id FK
        uuid pacote_sessao_id FK
        timestamptz data_hora_inicio
        text status
        text forma_pagamento
        int valor_cobrado_centavos
        text anotacoes_atendimento
        timestamptz concluido_em
        timestamptz created_at
        timestamptz updated_at
    }

    MENSAGENS_TEMPLATES {
        uuid id PK
        uuid user_id FK
        text tipo
        text titulo
        text conteudo
        boolean ativo
        timestamptz created_at
        timestamptz updated_at
    }

    MENSAGENS_FILA {
        uuid id PK
        uuid user_id FK
        uuid cliente_id FK
        uuid servico_id FK
        uuid origem_agendamento_id FK
        uuid template_id FK
        text tipo
        date data_referencia
        text status
        text texto_mensagem
        text wa_me_url
        boolean tem_agendamento_futuro
        timestamptz tratada_em
        text motivo_ignorado
        timestamptz created_at
    }
