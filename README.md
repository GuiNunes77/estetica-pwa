# Agenda & Fila Assistida — PWA para Estética

Aplicação web progressiva (PWA) mobile-first, otimizada para uso com uma mão no **Safari (iPhone)**, voltada para gestão de agenda flexível, compromissos particulares, combos com preço próprio, pacotes de sessões, registro de recebimentos com relatório e fila manual de mensagens via `wa.me`.

## Arquitetura e Stack

- **Frontend / PWA:** HTML/CSS/TS (deploy na **Vercel**)
- **Banco, Auth e RLS:** **Supabase** (PostgreSQL 15+, Auth com login único gerenciado internamente, políticas por `user_id` e funções RPC)
- **Automação diária:** Cron às `08:00` (`America/Sao_Paulo`) para popular a fila assistida com deduplicação
- **Engajamento:** geração de links `https://wa.me/...` com baixa manual (`PENDENTE`, `ENVIADA`, `IGNORADA`) e respeito a opt-out

## Destaques do Modelo de Dados

- **Agenda unificada (`eh_evento_particular`):** separa atendimentos profissionais (`false`) de eventos pessoais (`true`), mantendo estes fora do caixa e da fila de retornos.
- **Combos (`servicos` + `combo_itens`):** preço fechado independente sem alterar valores dos serviços avulsos, permitindo retornos individuais por item.
- **Pacotes (`pacotes` + `pacote_sessoes`):** venda de *N* sessões com abertura de agenda em lote/parcial via RPC `criar_pacote_com_sessoes`.
- **Faturamento sem duplicação:** RPC `resumo_faturamento` consolida receitas evitando somar sessões já quitadas em pacotes.

## Documentação e Artefatos

| Arquivo | Finalidade |
| :--- | :--- |
| `docs/01-der.mmd` | Mapa Entidade-Relacionamento completo |
| `docs/02-regras-de-negocio.md` | Regras financeiras, LGPD e casos de borda |
| `docs/03-diagrama-de-estados.mmd` | Transições de agendamentos, pacotes e fila |
| `docs/04-contrato-queries-rpc.md` | Mapeamento telas → Supabase / RPCs |
| `docs/05-checklist-aceite-mvp.md` | Roteiro de testes funcionais e Safari |
| `docs/assets/prototipo-5-telas-safari.jpg` | Referência visual das 5 telas |
| `supabase/migrations/001_schema_rls_rpcs.sql` | DDL consolidado, triggers, RLS e RPCs |

## Como Subir o Banco (Supabase)

1. Crie o projeto no Supabase e desative o cadastro público em **Authentication**.
2. Crie a conta da usuária em **Authentication → Users** (e-mail e senha).
3. Execute `supabase/migrations/001_schema_rls_rpcs.sql` no **SQL Editor**.
4. Opcionalmente, rode os templates iniciais em `supabase/seed/templates_iniciais.sql`.

## Variáveis de Ambiente (Vercel)

Veja `.env.example`:

```env
VITE_SUPABASE_URL=
VITE_SUPABASE_ANON_KEY=
