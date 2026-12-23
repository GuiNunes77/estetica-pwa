BEGIN;

WITH target_user AS (
  SELECT id AS user_id
  FROM auth.users
  WHERE email = 'EMAIL_DA_ESTETICISTA@exemplo.com' -- substitua pelo e-mail real
  LIMIT 1
),
defaults(tipo, titulo, conteudo, ativo) AS (
  VALUES
    (
      'ANIVERSARIO',
      'Feliz aniversário',
      'Oi, {{nome}}! Passando para te desejar um feliz aniversário, muita saúde e um dia incrível. Se quiser se presentear com um momento de autocuidado esta semana, é só me chamar por aqui!',
      TRUE
    ),
    (
      'RETORNO',
      'Retorno de procedimento',
      'Oi, {{nome}}! Tudo bem? Já completou o tempo ideal para o retorno de {{servico}}. Quer que eu veja os próximos horários disponíveis para você?',
      TRUE
    ),
    (
      'LEMBRETE',
      'Lembrete de agenda',
      'Oi, {{nome}}! Passando para lembrar do seu atendimento de {{servico}} em {{data}} às {{hora}}. Qualquer imprevisto, me avise por aqui.',
      TRUE
    ),
    (
      'POS_ATENDIMENTO',
      'Cuidados pós-atendimento',
      'Oi, {{nome}}! Como você está se sentindo após {{servico}}? Lembre-se de seguir as orientações da ficha e, se tiver qualquer dúvida, estou à disposição.',
      TRUE
    )
)
INSERT INTO public.mensagens_templates (user_id, tipo, titulo, conteudo, ativo)
SELECT
  u.user_id,
  d.tipo,
  d.titulo,
  d.conteudo,
  d.ativo
FROM target_user u
CROSS JOIN defaults d
ON CONFLICT (user_id, tipo) DO UPDATE
SET
  titulo     = EXCLUDED.titulo,
  conteudo   = EXCLUDED.conteudo,
  ativo      = EXCLUDED.ativo,
  updated_at = NOW();

COMMIT;
