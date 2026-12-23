# 03 — Diagrama de Estados (Ciclo de Vida)

> **Projeto:** Agenda & Fila Assistida (PWA para Estética)  
> **Stack:** Supabase (PostgreSQL 15+), Vercel, Safari (iPhone)  
> **Atualização:** Dezembro/2026

## Objetivo

Definir os estados válidos e as transições permitidas para as entidades operacionais do sistema (`agendamentos`, `pacotes`, `pacote_sessoes` e `mensagens_fila`), garantindo consistência entre a interface mobile, as triggers do PostgreSQL e o Cron diário (`08:00`, `America/Sao_Paulo`).

---

## 1. Agendamento (`agendamentos.status`)

Cobre tanto atendimentos profissionais (`eh_evento_particular = false`) quanto eventos particulares (`eh_evento_particular = true`).

```mermaid
stateDiagram-v2
    [*] --> AGENDADO : Criar (profissional ou particular)
    AGENDADO --> AGENDADO : Remarcar
    AGENDADO --> CONCLUIDO : Finalizar
    AGENDADO --> CANCELADO : Cancelar
    AGENDADO --> FALTOU : Faltou (apenas profissional)
    FALTOU --> AGENDADO : Reagendar
    CANCELADO --> AGENDADO : Reativar / Remarcar
```

### Regras de transição
- **Ao entrar em `CONCLUIDO`:** a trigger `trg_agendamento_status_change` preenche `concluido_em = NOW()` caso ainda esteja nulo.
- **Se `eh_evento_particular = false` e `pacote_sessao_id` preenchido:**
  - `AGENDADO -> CONCLUIDO`: marca a sessão correspondente em `pacote_sessoes` como `CONCLUIDA` e incrementa `pacotes.sessoes_consumidas`.
  - `AGENDADO -> CANCELADO`: libera o slot em `pacote_sessoes` (`status = 'A_AGENDAR'` e `agendamento_id = NULL`).
- **Se `eh_evento_particular = true`:** não altera pacotes, não entra em `resumo_faturamento` e não dispara `mensagens_fila`.

---

## 2. Pacote (`pacotes.status`)

Representa o contrato de *N* sessões vendidas para a cliente (ex.: 4 sessões de massagem).

```mermaid
stateDiagram-v2
    [*] --> ATIVO : Venda do pacote (RPC criar_pacote_com_sessoes)
    ATIVO --> CONCLUIDO : sessoes_consumidas == total_sessoes
    ATIVO --> CANCELADO : Cancelar pacote
```

### Regras de transição
- Nasce como `ATIVO` com `sessoes_consumidas = 0` e `valor_total_centavos` registrado na `data_compra`.
- Muda automaticamente para `CONCLUIDO` quando a última sessão é concluída (`sessoes_consumidas >= total_sessoes`).
- Enquanto estiver `ATIVO` e houver sessões `A_AGENDAR` ou `AGENDADA`, **não** gera mensagem de retorno no Cron.
- Se `CANCELADO`, não entra no cálculo da RPC `resumo_faturamento`.

---

## 3. Sessão do Pacote (`pacote_sessoes.status`)

Representa cada slot individual criado junto com o pacote.

```mermaid
stateDiagram-v2
    [*] --> A_AGENDAR : Pacote criado sem data
    [*] --> AGENDADA : Pacote criado com data
    A_AGENDAR --> AGENDADA : Definir data/hora (cria agendamento)
    AGENDADA --> CONCLUIDA : Agendamento concluído
    AGENDADA --> A_AGENDAR : Agendamento cancelado (libera slot)
    A_AGENDAR --> CANCELADA : Pacote cancelado
    AGENDADA --> CANCELADA : Pacote cancelado
```

### Regras de transição
- `A_AGENDAR`: `agendamento_id` permanece `NULL` até que a esteticista defina um horário.
- `AGENDADA`: vinculada a um `agendamento` com `forma_pagamento = 'PACOTE'` e `valor_cobrado_centavos = 0`.
- `CONCLUIDA`: estado final; a sessão não pode voltar para `A_AGENDAR`.

---

## 4. Fila de Mensagens (`mensagens_fila.status`)

Controla o fluxo manual assistido via `wa.me`.

```mermaid
stateDiagram-v2
    [*] --> PENDENTE : Cron 08:00 (BRT)
    [*] --> IGNORADA : Telefone inválido (motivo_ignorado = 'telefone_invalido')
    PENDENTE --> ENVIADA : Toque em "Marcar enviada"
    PENDENTE --> IGNORADA : Toque em "Ignorar"
```

### Regras de transição
- Itens `PENDENTE` não expiram no dia seguinte; permanecem na aba principal até serem tratados.
- Ao sair de `PENDENTE` para `ENVIADA` ou `IGNORADA`, preenche `tratada_em = NOW()`.
- Em `IGNORADA`, `motivo_ignorado` pode registrar o contexto (ex.: `telefone_invalido`, `ja_agendada`, `decisao_manual`).
- Itens `ENVIADA` e `IGNORADA` vão para as abas de histórico e respeitam a deduplicação diária (`UNIQUE NULLS NOT DISTINCT (user_id, cliente_id, servico_id, tipo, data_referencia)`).
