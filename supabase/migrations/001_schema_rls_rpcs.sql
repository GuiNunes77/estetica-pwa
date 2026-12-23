BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

CREATE TABLE IF NOT EXISTS public.clientes (
  id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id            UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  nome               TEXT NOT NULL CHECK (char_length(trim(nome)) > 0),
  telefone_e164      TEXT NOT NULL CHECK (telefone_e164 ~ '^[1-9][0-9]{7,14}$'),
  data_nascimento    DATE,
  observacoes_gerais TEXT,
  aceita_mensagens   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_clientes_user_nome
  ON public.clientes (user_id, nome);

CREATE INDEX IF NOT EXISTS idx_clientes_user_nascimento
  ON public.clientes (user_id, data_nascimento)
  WHERE aceita_mensagens = TRUE;

CREATE TRIGGER trg_clientes_updated_at
  BEFORE UPDATE ON public.clientes
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.servicos (
  id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  nome                   TEXT NOT NULL CHECK (char_length(trim(nome)) > 0),
  eh_combo               BOOLEAN NOT NULL DEFAULT FALSE,
  preco_padrao_centavos  INTEGER NOT NULL DEFAULT 0 CHECK (preco_padrao_centavos >= 0),
  duracao_min            INTEGER NOT NULL DEFAULT 30 CHECK (duracao_min > 0),
  intervalo_retorno_dias INTEGER CHECK (intervalo_retorno_dias IS NULL OR intervalo_retorno_dias > 0),
  ativo                  BOOLEAN NOT NULL DEFAULT TRUE,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_servicos_user_ativo
  ON public.servicos (user_id, ativo, nome);

CREATE TRIGGER trg_servicos_updated_at
  BEFORE UPDATE ON public.servicos
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.combo_itens (
  combo_id        UUID NOT NULL REFERENCES public.servicos(id) ON DELETE RESTRICT,
  servico_item_id UUID NOT NULL REFERENCES public.servicos(id) ON DELETE RESTRICT,
  PRIMARY KEY (combo_id, servico_item_id),
  CONSTRAINT chk_combo_item_diferente CHECK (combo_id <> servico_item_id)
);

CREATE INDEX IF NOT EXISTS idx_combo_itens_servico_item
  ON public.combo_itens (servico_item_id);

CREATE OR REPLACE FUNCTION public.validar_combo_item()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_combo_user UUID;
  v_combo_flag BOOLEAN;
  v_item_user  UUID;
  v_item_flag  BOOLEAN;
BEGIN
  SELECT user_id, eh_combo INTO v_combo_user, v_combo_flag
  FROM public.servicos WHERE id = NEW.combo_id;

  SELECT user_id, eh_combo INTO v_item_user, v_item_flag
  FROM public.servicos WHERE id = NEW.servico_item_id;

  IF v_combo_user IS NULL OR v_item_user IS NULL THEN
    RAISE EXCEPTION 'Serviço do combo não encontrado.';
  END IF;

  IF v_combo_user <> v_item_user THEN
    RAISE EXCEPTION 'Combo e item devem pertencer ao mesmo usuário.';
  END IF;

  IF v_combo_flag IS DISTINCT FROM TRUE THEN
    RAISE EXCEPTION 'combo_id deve apontar para um serviço com eh_combo = true.';
  END IF;

  IF v_item_flag IS DISTINCT FROM FALSE THEN
    RAISE EXCEPTION 'servico_item_id deve apontar para um serviço avulso (eh_combo = false).';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_combo_item
  BEFORE INSERT OR UPDATE ON public.combo_itens
  FOR EACH ROW
  EXECUTE FUNCTION public.validar_combo_item();

CREATE TABLE IF NOT EXISTS public.pacotes (
  id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id              UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  cliente_id           UUID NOT NULL REFERENCES public.clientes(id) ON DELETE RESTRICT,
  servico_id           UUID NOT NULL REFERENCES public.servicos(id) ON DELETE RESTRICT,
  total_sessoes        INTEGER NOT NULL CHECK (total_sessoes > 0),
  sessoes_consumidas   INTEGER NOT NULL DEFAULT 0 CHECK (sessoes_consumidas >= 0 AND sessoes_consumidas <= total_sessoes),
  valor_total_centavos INTEGER NOT NULL CHECK (valor_total_centavos >= 0),
  forma_pagamento      TEXT NOT NULL CHECK (forma_pagamento IN ('PIX', 'CARTAO', 'DINHEIRO')),
  status               TEXT NOT NULL DEFAULT 'ATIVO' CHECK (status IN ('ATIVO', 'CONCLUIDO', 'CANCELADO')),
  data_compra          DATE NOT NULL DEFAULT CURRENT_DATE,
  validade_ate         DATE,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_pacotes_user_cliente_status
  ON public.pacotes (user_id, cliente_id, status);

CREATE INDEX IF NOT EXISTS idx_pacotes_user_data_compra
  ON public.pacotes (user_id, data_compra);

CREATE TRIGGER trg_pacotes_updated_at
  BEFORE UPDATE ON public.pacotes
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.pacote_sessoes (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  pacote_id      UUID NOT NULL REFERENCES public.pacotes(id) ON DELETE CASCADE,
  agendamento_id UUID UNIQUE,
  numero_sessao  INTEGER NOT NULL CHECK (numero_sessao > 0),
  status         TEXT NOT NULL DEFAULT 'A_AGENDAR' CHECK (status IN ('A_AGENDAR', 'AGENDADA', 'CONCLUIDA', 'CANCELADA')),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (pacote_id, numero_sessao)
);

CREATE INDEX IF NOT EXISTS idx_pacote_sessoes_pacote_status
  ON public.pacote_sessoes (pacote_id, status);

CREATE TRIGGER trg_pacote_sessoes_updated_at
  BEFORE UPDATE ON public.pacote_sessoes
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.agendamentos (
  id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  eh_evento_particular   BOOLEAN NOT NULL DEFAULT FALSE,
  titulo_evento          TEXT,
  duracao_min            INTEGER CHECK (duracao_min IS NULL OR duracao_min > 0),
  cliente_id             UUID REFERENCES public.clientes(id) ON DELETE RESTRICT,
  servico_id             UUID REFERENCES public.servicos(id) ON DELETE RESTRICT,
  pacote_sessao_id       UUID UNIQUE REFERENCES public.pacote_sessoes(id) ON DELETE SET NULL,
  data_hora_inicio       TIMESTAMPTZ NOT NULL,
  status                 TEXT NOT NULL DEFAULT 'AGENDADO' CHECK (status IN ('AGENDADO', 'CONCLUIDO', 'CANCELADO', 'FALTOU')),
  forma_pagamento        TEXT NOT NULL DEFAULT 'NENHUM' CHECK (forma_pagamento IN ('PIX', 'CARTAO', 'DINHEIRO', 'PACOTE', 'NENHUM')),
  valor_cobrado_centavos INTEGER NOT NULL DEFAULT 0 CHECK (valor_cobrado_centavos >= 0),
  anotacoes_atendimento  TEXT,
  concluido_em           TIMESTAMPTZ,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_agendamento_tipo_consistencia CHECK (
    (
      eh_evento_particular = FALSE
      AND cliente_id IS NOT NULL
      AND servico_id IS NOT NULL
    )
    OR (
      eh_evento_particular = TRUE
      AND cliente_id IS NULL
      AND servico_id IS NULL
      AND pacote_sessao_id IS NULL
      AND forma_pagamento = 'NENHUM'
      AND valor_cobrado_centavos = 0
      AND titulo_evento IS NOT NULL
      AND char_length(trim(titulo_evento)) > 0
    )
  )
);

ALTER TABLE public.pacote_sessoes
  DROP CONSTRAINT IF EXISTS fk_pacote_sessoes_agendamento;

ALTER TABLE public.pacote_sessoes
  ADD CONSTRAINT fk_pacote_sessoes_agendamento
  FOREIGN KEY (agendamento_id) REFERENCES public.agendamentos(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_agendamentos_user_data
  ON public.agendamentos (user_id, data_hora_inicio);

CREATE INDEX IF NOT EXISTS idx_agendamentos_cliente_historico
  ON public.agendamentos (cliente_id, data_hora_inicio DESC)
  WHERE eh_evento_particular = FALSE;

CREATE INDEX IF NOT EXISTS idx_agendamentos_user_status_concluido
  ON public.agendamentos (user_id, status, concluido_em)
  WHERE eh_evento_particular = FALSE;

CREATE TRIGGER trg_agendamentos_updated_at
  BEFORE UPDATE ON public.agendamentos
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE FUNCTION public.on_agendamento_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_pacote_id  UUID;
  v_total      INTEGER;
  v_consumidas INTEGER;
BEGIN
  IF NEW.status = 'CONCLUIDO' AND NEW.concluido_em IS NULL THEN
    NEW.concluido_em = NOW();
  END IF;

  IF NEW.eh_evento_particular = FALSE AND NEW.pacote_sessao_id IS NOT NULL THEN
    SELECT pacote_id INTO v_pacote_id
    FROM public.pacote_sessoes
    WHERE id = NEW.pacote_sessao_id;

    IF v_pacote_id IS NOT NULL THEN
      IF NEW.status = 'CONCLUIDO' AND OLD.status IS DISTINCT FROM 'CONCLUIDO' THEN
        UPDATE public.pacote_sessoes
        SET status = 'CONCLUIDA', agendamento_id = NEW.id
        WHERE id = NEW.pacote_sessao_id;

        UPDATE public.pacotes
        SET sessoes_consumidas = LEAST(total_sessoes, sessoes_consumidas + 1)
        WHERE id = v_pacote_id
        RETURNING total_sessoes, sessoes_consumidas INTO v_total, v_consumidas;

        IF v_consumidas >= v_total THEN
          UPDATE public.pacotes
          SET status = 'CONCLUIDO'
          WHERE id = v_pacote_id AND status = 'ATIVO';
        END IF;
      ELSIF NEW.status = 'CANCELADO' AND OLD.status IS DISTINCT FROM 'CANCELADO' THEN
        UPDATE public.pacote_sessoes
        SET status = 'A_AGENDAR', agendamento_id = NULL
        WHERE id = NEW.pacote_sessao_id;
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_agendamento_status_change
  BEFORE UPDATE OF status ON public.agendamentos
  FOR EACH ROW
  EXECUTE FUNCTION public.on_agendamento_status_change();

CREATE TABLE IF NOT EXISTS public.mensagens_templates (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  tipo       TEXT NOT NULL CHECK (tipo IN ('ANIVERSARIO', 'RETORNO', 'LEMBRETE', 'POS_ATENDIMENTO')),
  titulo     TEXT NOT NULL CHECK (char_length(trim(titulo)) > 0),
  conteudo   TEXT NOT NULL CHECK (char_length(trim(conteudo)) > 0),
  ativo      BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, tipo)
);

CREATE TRIGGER trg_mensagens_templates_updated_at
  BEFORE UPDATE ON public.mensagens_templates
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.mensagens_fila (
  id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  cliente_id             UUID NOT NULL REFERENCES public.clientes(id) ON DELETE CASCADE,
  servico_id             UUID REFERENCES public.servicos(id) ON DELETE SET NULL,
  origem_agendamento_id  UUID REFERENCES public.agendamentos(id) ON DELETE SET NULL,
  template_id            UUID REFERENCES public.mensagens_templates(id) ON DELETE SET NULL,
  tipo                   TEXT NOT NULL CHECK (tipo IN ('ANIVERSARIO', 'RETORNO', 'LEMBRETE', 'POS_ATENDIMENTO')),
  data_referencia        DATE NOT NULL,
  status                 TEXT NOT NULL DEFAULT 'PENDENTE' CHECK (status IN ('PENDENTE', 'ENVIADA', 'IGNORADA')),
  texto_mensagem         TEXT NOT NULL,
  wa_me_url              TEXT NOT NULL,
  tem_agendamento_futuro BOOLEAN NOT NULL DEFAULT FALSE,
  tratada_em             TIMESTAMPTZ,
  motivo_ignorado        TEXT,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_fila_dedup UNIQUE NULLS NOT DISTINCT (user_id, cliente_id, servico_id, tipo, data_referencia)
);

CREATE INDEX IF NOT EXISTS idx_fila_user_status_data
  ON public.mensagens_fila (user_id, status, data_referencia DESC, created_at ASC);

ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.servicos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.combo_itens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pacotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pacote_sessoes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.agendamentos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mensagens_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.mensagens_fila ENABLE ROW LEVEL SECURITY;

CREATE POLICY clientes_owner_all ON public.clientes
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY servicos_owner_all ON public.servicos
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY combo_itens_owner_all ON public.combo_itens
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.servicos s
      WHERE s.id = combo_itens.combo_id AND s.user_id = auth.uid()
    )
  ) WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.servicos s
      WHERE s.id = combo_itens.combo_id AND s.user_id = auth.uid()
    )
  );

CREATE POLICY pacotes_owner_all ON public.pacotes
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY pacote_sessoes_owner_all ON public.pacote_sessoes
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.pacotes p
      WHERE p.id = pacote_sessoes.pacote_id AND p.user_id = auth.uid()
    )
  ) WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.pacotes p
      WHERE p.id = pacote_sessoes.pacote_id AND p.user_id = auth.uid()
    )
  );

CREATE POLICY agendamentos_owner_all ON public.agendamentos
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY templates_owner_all ON public.mensagens_templates
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY fila_owner_all ON public.mensagens_fila
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.criar_pacote_com_sessoes(
  p_cliente_id           UUID,
  p_servico_id           UUID,
  p_total_sessoes        INTEGER,
  p_valor_total_centavos INTEGER,
  p_forma_pagamento      TEXT,
  p_datas_sessoes        TIMESTAMPTZ[] DEFAULT ARRAY[]::TIMESTAMPTZ[],
  p_validade_ate         DATE DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
  v_user_id        UUID := auth.uid();
  v_pacote_id      UUID;
  v_i              INTEGER;
  v_data_hora      TIMESTAMPTZ;
  v_sessao_id      UUID;
  v_agendamento_id UUID;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Usuário não autenticado.';
  END IF;

  INSERT INTO public.pacotes (
    user_id, cliente_id, servico_id, total_sessoes,
    valor_total_centavos, forma_pagamento, validade_ate
  )
  VALUES (
    v_user_id, p_cliente_id, p_servico_id, p_total_sessoes,
    p_valor_total_centavos, p_forma_pagamento, p_validade_ate
  )
  RETURNING id INTO v_pacote_id;

  FOR v_i IN 1..p_total_sessoes LOOP
    v_data_hora := CASE
      WHEN array_length(p_datas_sessoes, 1) >= v_i THEN p_datas_sessoes[v_i]
      ELSE NULL
    END;

    INSERT INTO public.pacote_sessoes (pacote_id, numero_sessao, status)
    VALUES (
      v_pacote_id,
      v_i,
      CASE WHEN v_data_hora IS NOT NULL THEN 'AGENDADA' ELSE 'A_AGENDAR' END
    )
    RETURNING id INTO v_sessao_id;

    IF v_data_hora IS NOT NULL THEN
      INSERT INTO public.agendamentos (
        user_id, eh_evento_particular, cliente_id, servico_id, pacote_sessao_id,
        data_hora_inicio, status, forma_pagamento, valor_cobrado_centavos
      )
      VALUES (
        v_user_id, FALSE, p_cliente_id, p_servico_id, v_sessao_id,
        v_data_hora, 'AGENDADO', 'PACOTE', 0
      )
      RETURNING id INTO v_agendamento_id;

      UPDATE public.pacote_sessoes
      SET agendamento_id = v_agendamento_id
      WHERE id = v_sessao_id;
    END IF;
  END LOOP;

  RETURN v_pacote_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.resumo_faturamento(
  p_data_inicio DATE,
  p_data_fim    DATE
)
RETURNS TABLE (
  total_centavos    BIGINT,
  pix_centavos      BIGINT,
  cartao_centavos   BIGINT,
  dinheiro_centavos BIGINT
)
LANGUAGE sql
SECURITY INVOKER
STABLE
AS $$
  WITH receitas AS (
    SELECT
      forma_pagamento,
      valor_cobrado_centavos::BIGINT AS valor
    FROM public.agendamentos
    WHERE user_id = auth.uid()
      AND eh_evento_particular = FALSE
      AND status = 'CONCLUIDO'
      AND forma_pagamento IN ('PIX', 'CARTAO', 'DINHEIRO')
      AND (concluido_em AT TIME ZONE 'America/Sao_Paulo')::DATE BETWEEN p_data_inicio AND p_data_fim

    UNION ALL

    SELECT
      forma_pagamento,
      valor_total_centavos::BIGINT AS valor
    FROM public.pacotes
    WHERE user_id = auth.uid()
      AND status <> 'CANCELADO'
      AND data_compra BETWEEN p_data_inicio AND p_data_fim
  )
  SELECT
    COALESCE(SUM(valor), 0) AS total_centavos,
    COALESCE(SUM(valor) FILTER (WHERE forma_pagamento = 'PIX'), 0) AS pix_centavos,
    COALESCE(SUM(valor) FILTER (WHERE forma_pagamento = 'CARTAO'), 0) AS cartao_centavos,
    COALESCE(SUM(valor) FILTER (WHERE forma_pagamento = 'DINHEIRO'), 0) AS dinheiro_centavos
  FROM receitas;
$$;

COMMIT;
