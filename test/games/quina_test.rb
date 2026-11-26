# frozen_string_literal: true

require 'test_helper'

class QuinaAvaliacaoTest < Minitest::Test
  R = Arcade::Games::Quina::Regras

  def av(chute, resposta)
    R.avaliar(chute, resposta).map { |s| { certa: 'C', presente: 'P', ausente: '-' }[s] }.join
  end

  def test_arara_contra_radar
    # RADAR tem 2 A e 2 R: só os dois primeiros A e os dois R de ARARA ficam amarelos.
    assert_equal 'PPPP-', av('ARARA', 'RADAR')
  end

  def test_radar_contra_arara
    assert_equal 'PP-PP', av('RADAR', 'ARARA')
  end

  def test_verde_tem_prioridade_sobre_amarelo_anterior
    # SALSA tem 2 S, ambos acertados nas posições 1 e 4: os outros S não são "presente".
    assert_equal 'C--C-', av('SSSSS', 'SALSA')
  end

  def test_letra_repetida_no_chute_com_uma_so_na_resposta
    assert_equal 'CP---', av('PAPAI', 'PORTA')
  end

  def test_amarelo_limitado_pelo_que_sobra
    assert_equal 'PPC--', av('ERROS', 'TERRA')
  end

  def test_acerto_total
    assert_equal 'CCCCC', av('TERRA', 'TERRA')
  end
end

class QuinaRegrasTest < Minitest::Test
  R = Arcade::Games::Quina::Regras

  def test_so_aceita_palavras_do_dicionario_e_nao_gasta_tentativa
    r = R.new(rng: Random.new(1), resposta: 'terra')
    assert_equal :desconhecida, r.chutar('xyzwk')
    assert_equal :tamanho, r.chutar('mar')
    assert_equal 6, r.restantes
    assert_equal :ok, r.chutar('praia')
    assert_equal 5, r.restantes
  end

  def test_acentos_sao_ignorados
    r = R.new(rng: Random.new(1), resposta: 'limão')
    assert_equal 'LIMAO', r.resposta
    assert_equal 'LIMÃO', r.resposta_exibicao
    assert_equal :ok, r.chutar('Limao')
    assert r.acertou?
  end

  def test_teclado_guarda_a_melhor_informacao
    r = R.new(rng: Random.new(1), resposta: 'terra')
    assert_equal :ok, r.chutar('ENTRE') # E presente, N ausente, T presente, R certa
    assert_equal :ok, r.chutar('TERRA')
    tec = r.teclado
    assert_equal :certa, tec['E']
    assert_equal :certa, tec['T']
    assert_equal :ausente, tec['N']
    assert_equal :presente, r.teclado(ate: 1)['E']
  end

  def test_seis_erros_encerram
    r = R.new(rng: Random.new(1), resposta: 'terra')
    %w[praia nuvem chuva pedra folha campo].each { |p| assert_equal :ok, r.chutar(p) }
    assert r.encerrado?
    refute r.acertou?
    assert_equal :encerrado, r.chutar('terra')
  end

  def test_seed_fixa_sorteia_mesma_palavra
    assert_equal R.new(rng: Random.new(7)).resposta, R.new(rng: Random.new(7)).resposta
  end

  def test_premios_vem_da_economy
    eco = Arcade::Economy
    assert_equal eco::QUINA[:gems][1], eco.premio_quina(1)[:gems]
    assert_operator eco.premio_quina(1)[:pontos], :>, eco.premio_quina(6)[:pontos]
    assert_equal({ gems: 0, pontos: 0, vitoria: false }, eco.premio_quina(nil))
  end
end

class PalavrasTest < Minitest::Test
  P = Arcade::Games::Palavras

  def test_arquivo_bem_formado_e_sem_duplicadas
    linhas = File.readlines(P::CAMINHO_PADRAO, encoding: 'UTF-8').map(&:strip)
                 .reject { |l| l.empty? || l.start_with?('#') }
    assert(linhas.all? { |l| l.match?(/\A[^;]+;[^;]+\z/) }, 'formato palavra;categoria')
    normais = linhas.map { |l| P.normalizar(l.split(';').first) }
    assert_equal normais.size, normais.uniq.size, 'palavras repetidas após tirar acentos'
    assert(normais.all? { |n| n.match?(/\A[A-Z]+\z/) })
  end

  def test_tem_palavras_suficientes_para_o_quina
    banco = P.padrao
    assert_operator banco.sorteaveis(tamanho: 5).size, :>=, 250
    assert_operator banco.com_tamanho(5).size, :>=, 600
    refute(banco.sorteaveis.any? { |e| e.categoria == '-' })
  end

  def test_ignora_lixo_e_linhas_invalidas
    banco = P.new(["# comentário\n", "\n", "bola;objeto\n", "sem_categoria\n", "BOLA;outra\n", "a1b2;x\n"])
    assert_equal ['BOLA'], banco.entradas.map(&:normal)
  end
end

class QuinaJogoTest < Minitest::Test
  def test_partida_vencida_pela_tela
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir).criar_perfil('Ana')
      ctx = build_ctx(dir)
      app = build_app(ctx)
      app.manager.push(Arcade::UI::Screens::Login.new(ctx))
      press(app, :enter) # pula logo
      press(app, :enter) # entra como Ana
      press(app, :down, :enter) # Quina é o 2º jogo
      jogo = app.manager.current.game
      assert_kind_of Arcade::Games::Quina::Jogo, jogo

      press(app, 'xyzwk', :enter)
      assert_includes screen(app), 'não está no dicionário'
      5.times { press(app, :backspace) }

      press(app, jogo.regras.resposta.downcase, :enter)
      press(app, ticks: 60) # deixa a revelação terminar
      assert_includes screen(app), 'Acertou em 1 tentativa(s)!'
      press(app, :enter) # continuar
      press(app, :enter, ticks: 60)
      assert_includes screen(app), '★ Vitória! ★'
      gems = Arcade::Economy::QUINA[:gems][1]
      assert_equal Arcade::Economy::GEMS_INICIAIS + gems, Arcade::Store::Banco.abrir(dir).perfil('ana').gems
    end
  end
end
