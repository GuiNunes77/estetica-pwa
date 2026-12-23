# 02 — Dicionário de Regras de Negócio e Casos de Borda

> **Projeto:** Agenda & Fila Assistida (PWA para Estética)  
> **Atualização:** Dezembro/2026

## 1. Agenda e Eventos Particulares

- **Grade flexível:** não há horário rígido de expediente nem intervalo obrigatório entre compromissos.
- **Atendimento profissional (`eh_evento_particular = false`):**
  - Exige `cliente_id` e `servico_id`.
  - Participa do faturamento e da geração de retornos/alertas na fila.
- **Evento particular (`eh_evento_particular = true`):**
  - Exige `titulo_evento` preenchido (`duracao_min` opcional).
  - Mantém `cliente_id`, `servico_id` e `pacote_sessao_id` como `NULL`.
  - Grava `forma_pagamento = 'NENHUM'` e `valor_cobrado_centavos = 0`.
  - **Nunca** entra no faturamento (PDF) nem em `mensagens_fila`.
- **Valores editáveis:** `agendamentos.valor_cobrado_centavos` pode diferir de `servicos.preco_padrao_centavos` sem alterar o catálogo.

## 2. Catálogo, Combos e Preservação de Histórico

- **Desativação segura:** serviços antigos usam `ativo = false` (`ON DELETE RESTRICT`) para não quebrar histórico de atendimentos nem relatórios antigos.
- **Combos (`eh_combo = true`):**
  - Guardam preço fechado próprio em `servicos.preco_padrao_centavos`.
  - Alterar o preço do combo **não** afeta o valor dos serviços avulsos em `combo_itens` (e vice-versa).

## 3. Pacotes e Faturamento (Prevenção de Dupla Contagem)

- A receita do pacote é contabilizada em `pacotes.valor_total_centavos` na data da compra (`data_compra`).
- Cada `agendamento` vinculado a uma sessão de pacote nasce com `forma_pagamento = 'PACOTE'` e `valor_cobrado_centavos = 0`.
- **Fórmula do relatório PDF (`resumo_faturamento`):**

```sql
SUM(agendamentos.valor_cobrado_centavos) -- eh_evento_particular = false AND status = 'CONCLUIDO' AND forma_pagamento IN ('PIX', 'CARTAO', 'DINHEIRO')
+
SUM(pacotes.valor_total_centavos)        -- status <> 'CANCELADO'
