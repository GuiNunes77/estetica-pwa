# 04 — Contrato de Queries e RPCs (Telas → Supabase)

> **Projeto:** Agenda & Fila Assistida (PWA para Estética)  
> **Atualização:** Dezembro/2026

## Mapa de Operações

| Tela (Safari / iPhone) | Ação | Operação no Supabase |
| :--- | :--- | :--- |
| **Login** | Entrar / manter sessão | `supabase.auth.signInWithPassword({ email, password })` |
| **Agenda** | Listar dia/semana | `GET /agendamentos?select=*,clientes(nome),servicos(nome)` *(exibe `titulo_evento` se `eh_evento_particular = true`)* |
| **Agenda** | Atualizar / remarcar / concluir / cancelar | `PATCH /agendamentos?id=eq.{id}` |
| **Novo Agendamento** | Criar atendimento avulso ou combo | `POST /agendamentos` *(com `eh_evento_particular = false`)* |
| **Novo Agendamento** | Criar evento particular | `POST /agendamentos` *(com `eh_evento_particular = true`, `titulo_evento`, `duracao_min`, `forma_pagamento = 'NENHUM'`, `valor_cobrado_centavos = 0`)* |
| **Novo Agendamento** | Vender pacote + *N* sessões | `RPC criar_pacote_com_sessoes(...)` |
| **Clientes & Histórico** | Buscar / criar / editar / opt-out | `GET` / `POST` / `PATCH /clientes` |
| **Clientes & Histórico** | Linha do tempo profissional | `GET /agendamentos?cliente_id=eq.{id}&eh_evento_particular=eq.false&order=data_hora_inicio.desc` |
| **Serviços & Combos** | Listar / criar / desativar | `GET` / `POST` / `PATCH /servicos` + `POST` / `DELETE /combo_itens` |
| **Mensagens (Fila)** | Listar por aba | `GET /mensagens_fila?status=eq.PENDENTE&order=created_at.asc` |
| **Mensagens (Fila)** | Dar baixa | `PATCH /mensagens_fila?id=eq.{id}` *(`status`, `tratada_em`, `motivo_ignorado`)* |
| **Mensagens (Templates)** | Editar textos padrão | `GET` / `PATCH /mensagens_templates` |
| **Faturamento (PDF)** | Resumo do período | `RPC resumo_faturamento(p_data_inicio, p_data_fim)` |
