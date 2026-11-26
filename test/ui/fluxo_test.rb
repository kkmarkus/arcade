# frozen_string_literal: true

require 'test_helper'

# Testes de integração das telas: eventos entram pelo App, a tela sai no Canvas.
class FluxoTest < Minitest::Test
  Screens = Arcade::UI::Screens

  # Jogo mínimo para exercitar a interface comum: Enter vence, 'x' perde.
  class JogoDeTeste < Arcade::Core::Game
    info id: :jogo_de_teste, nome: 'Jogo de Teste', tipo: :habilidade, ordem: 0, descricao: 'Só para testes.'

    def update(events)
      events.each do |e|
        @fim = :vitoria if e.key == :enter
        @fim = :derrota if e.char?('x')
      end
      invalidate! unless events.empty?
    end

    def render(canvas) = canvas.write(0, 0, "JOGANDO #{@fim}")
    def finished? = !@fim.nil?
    def result = { gems: 40, pontos: 12, stats: { vitoria: @fim == :vitoria } }
  end
  # Subclasses de Game se registram ao serem definidas; aqui o registro só vale dentro de cada teste.
  Arcade::Core::Registry.unregister(JogoDeTeste)

  def setup
    Arcade::Core::Registry.register(JogoDeTeste)
  end

  def teardown
    Arcade::Core::Registry.unregister(JogoDeTeste)
  end

  def iniciar(dir)
    ctx = build_ctx(dir)
    app = build_app(ctx)
    app.manager.push(Screens::Login.new(ctx))
    press(app, :enter) # pula animação do logo
    [ctx, app]
  end

  def test_cria_perfil_sem_pin_e_chega_ao_menu
    with_tmpdir do |dir|
      ctx, app = iniciar(dir)
      assert_includes screen(app), 'Quem vai jogar?'
      press(app, :enter) # "Novo perfil" é o primeiro item sem perfis
      assert_includes screen(app), 'Qual é o seu nome?'
      press(app, 'Zé', :enter)
      assert_includes screen(app), 'Proteger o perfil de Zé com PIN?'
      press(app, :enter) # Sem PIN
      assert_includes screen(app), 'Olá, Zé!'
      assert_includes screen(app), 'Jogo de Teste'
      assert_includes screen(app), "💎 #{Arcade::Economy::GEMS_INICIAIS}"
      assert_equal 'ze', ctx.perfil.id
      assert Arcade::Store::Banco.abrir(dir).perfil('ze'), 'perfil gravado em disco'
    end
  end

  def test_pin_errado_bloqueia_e_certo_entra
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir).criar_perfil('Ana', pin: '4321')
      _ctx, app = iniciar(dir)
      assert_includes screen(app), 'Ana 🔒'
      press(app, :enter)
      assert_includes screen(app), 'PIN de Ana'
      press(app, '1111')
      assert_includes screen(app), 'PIN incorreto. Tentativas restantes: 2'
      press(app, '4321')
      assert_includes screen(app), 'Olá, Ana!'
    end
  end

  def test_bonus_diario_aparece_no_login
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir, hoje: -> { Date.new(2026, 11, 25) }).criar_perfil('Ana')
      ctx, app = iniciar(dir)
      press(app, :enter)
      assert_includes screen(app), 'Bônus diário!'
      press(app, :enter)
      assert_includes screen(app), 'Olá, Ana!'
      assert_equal Arcade::Economy::GEMS_INICIAIS + Arcade::Economy::BONUS_DIARIO, ctx.perfil_atual.gems
    end
  end

  def test_partida_completa_grava_e_mostra_recompensa_calculada_uma_vez
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir).criar_perfil('Ana')
      ctx, app = iniciar(dir)
      press(app, :enter) # entra como Ana
      press(app, :enter) # escolhe Jogo de Teste
      assert_includes screen(app), 'JOGANDO'
      calls = 0
      original = Arcade::Economy.method(:liquidar)
      Arcade::Economy.stub(:liquidar, lambda { |**kw|
        calls += 1
        original.call(**kw)
      }) do
        press(app, :enter) # vence
        press(app, :enter, ticks: 60) # pula animação do resultado
      end
      assert_equal 1, calls, 'a recompensa é calculada uma única vez'
      tela = screen(app)
      assert_includes tela, '★ Vitória! ★'
      assert_includes tela, '💎 +40'
      assert_includes tela, '#1 no ranking'
      assert_equal Arcade::Economy::GEMS_INICIAIS + 40, Arcade::Store::Banco.abrir(dir).perfil('ana').gems
      assert_equal 1, ctx.perfil_atual.streak
    end
  end

  def test_esc_no_jogo_pede_confirmacao_e_conta_derrota
    with_tmpdir do |dir|
      Arcade::Store::Banco.abrir(dir).criar_perfil('Ana')
      _ctx, app = iniciar(dir)
      press(app, :enter)
      press(app, :enter)
      press(app, :esc)
      assert_includes screen(app), 'Sair da partida?'
      press(app, :down, :enter) # "Sim"
      press(app, :enter, ticks: 60)
      assert_includes screen(app), 'Fim de jogo'
      stats = Arcade::Store::Banco.abrir(dir).perfil('ana').stats(:jogo_de_teste)
      assert_equal 1, stats['partidas']
      assert_equal 0, stats['gems']
    end
  end

  def test_terminal_pequeno_mostra_aviso
    with_tmpdir do |dir|
      ctx, app = iniciar(dir)
      ctx.terminal.cols = 60
      ctx.terminal.rows = 20
      press(app)
      assert_includes screen(app), 'Terminal pequeno demais'
      assert_includes screen(app), 'Atual: 60x20'
    end
  end

  def test_aviso_de_arquivo_corrompido_aparece
    with_tmpdir do |dir|
      b = Arcade::Store::Banco.abrir(dir)
      b.criar_perfil('Ana')
      b.criar_perfil('Bia') # .bak agora tem Ana
      File.write(File.join(dir, 'arcade.json'), '{quebrado')
      _ctx, app = iniciar(dir)
      press(app)
      assert_includes screen(app), 'corrompido'
      press(app, :enter)
      assert_includes screen(app), 'Ana'
    end
  end

  def test_ctrl_c_encerra_o_loop
    with_tmpdir do |dir|
      _ctx, app = iniciar(dir)
      assert_equal :quit, press(app, :interrupt)
    end
  end
end
