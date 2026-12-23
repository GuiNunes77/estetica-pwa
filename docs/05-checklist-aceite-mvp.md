# 05 — Plano de Testes e Checklist de Aceite (MVP)

> **Projeto:** Agenda & Fila Assistida (PWA para Estética)  
> **Atualização:** Dezembro/2026

## Cadastro, Combos, Pacotes e Eventos Particulares

- [ ] Criar serviços avulsos (*Limpeza de Pele* e *Design de Sobrancelha*) e um combo vinculado sem alterar os preços individuais.
- [ ] Criar pacote de 4 sessões (2 agendadas e 2 `A_AGENDAR`) e confirmar 4 registros em `pacote_sessoes`.
- [ ] Criar evento particular (`eh_evento_particular = true`) e confirmar que não exige cliente/serviço e não entra no PDF.
- [ ] Desativar um serviço (`ativo = false`) e confirmar que ele some dos novos agendamentos, mantendo o histórico antigo.

## Agenda e Faturamento (PDF)

- [ ] Registrar desconto em um atendimento e validar a soma correta em `resumo_faturamento`.
- [ ] Concluir 1 sessão de pacote e gerar o PDF do mês confirmando que não houve dupla contagem.
- [ ] Cancelar uma sessão agendada de pacote e verificar o retorno do slot para `A_AGENDAR`.

## Fila Assistida, Cron e Segurança (RLS)

- [ ] Desativar `aceita_mensagens` em cliente aniversariante e confirmar que ela não entra na fila do Cron.
- [ ] Rodar o Cron 2x no mesmo dia e confirmar zero duplicatas em `mensagens_fila`.
- [ ] Concluir um combo e validar geração de retornos independentes por item de `combo_itens`.
- [ ] Confirmar alerta `tem_agendamento_futuro` em card de retorno (ignorando eventos particulares).

## Safari (iPhone) e PWA

- [ ] Abrir link `wa.me` no Safari e validar texto/emojis sem caracteres quebrados.
- [ ] Confirmar área segura inferior (home indicator), instalação na tela inicial e persistência do login.
