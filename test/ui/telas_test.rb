# frozen_string_literal: true

require 'test_helper'

# Perfil, ranking com abas e configurações.
class TelasTest < Minitest::Test
  Screens = Arcade::UI::Screens

  def preparar(dir)
    ctx = build_ctx(dir)
    ctx.perfil = ctx.banco.criar_perfil('Ana')
    [ctx, build_app(ctx)]
  end

  def abrir(app, cena)
    app.manager.push(cena)
    press(app)
  end

  def test_menu_tem_perfil_ranking_e_configuracoes
    with_tmpdir do |dir|
      ctx, app = preparar(dir)
      abrir(app, Screens::MenuPrincipal.new(ctx))
      %w[Perfil Ranking Configurações].each { |item| assert_includes screen(app), item }
    end
  end

  def test_perfil_mostra_estatisticas_por_jogo
    with_tmpdir do |dir|
      ctx, app = preparar(dir)
      quina = Arcade::Games::Quina::Jogo.info
      ctx.banco.registrar_partida(ctx.perfil, quina, { gems: 45, pontos: 400, stats: { vitoria: true } })
      ctx.banco.registrar_partida(ctx.perfil, quina, { gems: 0, pontos: 0, stats: { vitoria: false } })
      abrir(app, Screens::Perfil.new(ctx))
      linha = screen(app).lines.find { |l| l.include?('Quina') }
      assert_match(/Quina\s+2\s+1\s+400\s+\+45/, linha)
      assert_includes screen(app), 'Total de partidas: 2'
      Arcade::Core::Registry.all.each { |g| assert_includes screen(app), g.info[:nome] }
    end
  end

  def test_ranking_tem_uma_aba_por_jogo_e_destaca_o_jogador
    with_tmpdir do |dir|
      ctx, app = preparar(dir)
      bia = ctx.banco.criar_perfil('Bia')
      cobrinha = Arcade::Games::Cobrinha::Jogo.info
      ctx.banco.registrar_partida(bia, cobrinha, { gems: 0, pontos: 30, stats: {} })
      ctx.banco.registrar_partida(ctx.perfil, cobrinha, { gems: 0, pontos: 12, stats: {} })
      cena = Screens::Ranking.new(ctx)
      abrir(app, cena)
      tela = screen(app)
      assert_includes tela, '🥇     Bia'
      assert_includes tela, '🥈     Ana'

      press(app, :right)
      assert_equal 1, cena.aba
      assert_includes screen(app), 'Ninguém pontuou neste jogo ainda'
      press(app, :left, :left)
      assert_equal Arcade::Core::Registry.all.size - 1, cena.aba, 'dá a volta'
      assert_includes screen(app), 'Par Perfeito'
    end
  end

  def test_configuracoes_trocam_e_gravam_na_hora
    with_tmpdir do |dir|
      ctx, app = preparar(dir)
      cena = Screens::Configuracoes.new(ctx, env: {})
      abrir(app, cena)
      press(app, :right) # velocidade: normal -> rápida
      assert_equal 'rapida', Arcade::Store::Banco.abrir(dir).config['velocidade']
      jogo = Arcade::Games::Cobrinha::Jogo.new(ctx: ctx, rng: Random.new(1))
      assert_equal Arcade::Games::Cobrinha::Regras::VELOCIDADES['rapida'], jogo.regras.ticks_por_passo

      press(app, :down, :right, :right, :right) # cores: auto -> truecolor -> 16 -> sem cores
      assert_equal 'nenhuma', ctx.config['cores']
      assert_equal :none, ctx.theme.mode

      press(app, :down, :right) # som: desligado
      assert_equal false, ctx.config['som']
      ctx.bell
      assert_empty ctx.drain_sons, 'sem som, nenhum \a'

      press(app, :down, :right) # idioma: en
      assert_equal 'en', Arcade::Store::Banco.abrir(dir).config['idioma']
      assert_includes screen(app), 'Settings'
      assert_includes screen(app), 'Snake speed'
    end
  end

  def test_som_ligado_emite_bel
    with_tmpdir do |dir|
      ctx, = preparar(dir)
      ctx.bell
      assert_equal "\a", ctx.drain_sons
    end
  end

  def test_no_color_avisa_e_vence_a_configuracao
    with_tmpdir do |dir|
      ctx, app = preparar(dir)
      abrir(app, Screens::Configuracoes.new(ctx, env: { 'NO_COLOR' => '1' }))
      press(app, :down, :right) # tenta truecolor
      assert_equal :none, ctx.theme.mode
      assert_includes screen(app), 'NO_COLOR está definido'
    end
  end
end
