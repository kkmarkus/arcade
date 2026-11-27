# frozen_string_literal: true

require 'test_helper'

class ClockTest < Minitest::Test
  def test_passo_fixo_independente_do_frame
    now = 0.0
    clock = Arcade::Core::Clock.new(tick_rate: 10, now: -> { now })
    now = 0.05
    assert_equal 0, clock.ticks_due
    now = 0.25
    assert_equal 2, clock.ticks_due
    now = 0.30
    assert_equal 1, clock.ticks_due
  end

  def test_limita_ticks_apos_travada
    now = 0.0
    clock = Arcade::Core::Clock.new(tick_rate: 60, now: -> { now })
    now = 10.0
    assert_equal Arcade::Core::Clock::MAX_TICKS_PER_FRAME, clock.ticks_due
  end

  def test_wait_ticks_dorme_ate_proximo_tick
    now = 0.0
    slept = []
    clock = Arcade::Core::Clock.new(tick_rate: 10, now: -> { now }, sleeper: lambda { |s|
      slept << s
      now += s
    })
    assert_equal 1, clock.wait_ticks
    assert_in_delta 0.1, slept.first, 0.0001
  end
end

class SceneManagerTest < Minitest::Test
  class Fake < Arcade::Core::Scene
    attr_reader :log

    def initialize(name, overlay: false)
      super(nil)
      @name = name
      @overlay = overlay
      @log = []
    end

    def overlay? = @overlay
    def update(events) = @log << [:update, events.size]
    def render(canvas) = canvas.write(0, 0, @name)

    def resumed
      super
      @log << :resumed
    end
  end

  def test_pilha_push_pop_resumed
    m = Arcade::Core::SceneManager.new
    a = m.push(Fake.new('A'))
    b = m.push(Fake.new('B'))
    assert_same b, m.current
    m.update([1, 2])
    assert_equal [[:update, 2]], b.log
    assert_empty a.log
    m.pop
    assert_same a, m.current
    assert_includes a.log, :resumed
  end

  def test_so_redesenha_quando_sujo
    m = Arcade::Core::SceneManager.new
    m.push(Fake.new('A'))
    c = Arcade::UI::Canvas.new(5, 1)
    assert m.dirty?
    m.render(c)
    refute m.dirty?
    m.current.invalidate!
    assert m.dirty?
  end

  def test_overlay_desenha_cena_de_baixo
    m = Arcade::Core::SceneManager.new
    m.push(Fake.new('ABCDE'))
    m.push(Fake.new('x', overlay: true))
    c = Arcade::UI::Canvas.new(5, 1)
    m.render(c)
    assert_equal 'xBCDE', c.plain_lines.first
  end
end

class RegistryTest < Minitest::Test
  def test_subclasse_com_info_entra_no_menu
    klass = Class.new(Arcade::Core::Game) { info id: :teste_registro, nome: 'Teste', tipo: :habilidade }
    assert_includes Arcade::Core::Registry.all, klass
    assert_equal klass, Arcade::Core::Registry.find(:teste_registro)
  ensure
    Arcade::Core::Registry.unregister(klass)
  end

  def test_classe_abstrata_sem_info_nao_aparece
    klass = Class.new(Arcade::Core::Game)
    refute_includes Arcade::Core::Registry.all, klass
  ensure
    Arcade::Core::Registry.unregister(klass)
  end
end

class TerminalTest < Minitest::Test
  def test_sessao_restaura_terminal_mesmo_com_excecao
    out = StringIO.new
    term = Arcade::Core::Terminal.new(out: out, console: nil)
    assert_raises(RuntimeError) { term.session { raise 'boom' } }
    assert_includes out.string, "\e[?1049h"
    assert_includes out.string, "\e[?25l"
    assert out.string.end_with?(Arcade::Core::Terminal::LEAVE)
  end

  def test_tamanho_padrao_sem_console
    term = Arcade::Core::Terminal.new(out: StringIO.new, console: nil)
    assert_equal [80, 24], term.size
  end
end

class InputTest < Minitest::Test
  # IO falso que imita read_nonblock: cada chamada devolve o próximo pedaço "chegado".
  # Não usa IO.pipe, que não tem leitura não bloqueante no Windows.
  class FakeIO
    def initialize = @chegadas = []
    def chega(dados) = @chegadas << dados.b

    def read_nonblock(_max, exception: true)
      return @chegadas.shift unless @chegadas.empty?
      raise IO::WaitReadable unless exception == false

      :wait_readable
    end
  end

  def novo_input
    io = FakeIO.new
    [io, Arcade::Core::Input.new(io: io, threaded: false)]
  end

  def test_le_sem_bloquear_e_acumula_fila
    io, input = novo_input
    assert_empty input.poll
    io.chega("\e[Aab")
    assert_equal %w[up a b], input.poll.map(&:to_s)
    assert_empty input.poll
  end

  def test_varios_pacotes_entre_dois_frames_viram_uma_fila
    io, input = novo_input
    io.chega('a')
    io.chega("\e[B")
    io.chega('c')
    assert_equal %w[a down c], input.poll.map(&:to_s)
  end

  def test_seta_partida_entre_duas_leituras
    io, input = novo_input
    io.chega("\e")
    assert_empty input.poll, 'ainda pode ser o começo de uma seta'
    io.chega('[B')
    assert_equal %w[down], input.poll.map(&:to_s)
    io.chega("x\e[1;")
    assert_equal %w[x], input.poll.map(&:to_s)
    io.chega('5A')
    assert_empty input.poll, 'CSI com modificador desconhecido é descartado inteiro'
  end

  def test_esc_sozinho_sai_na_leitura_seguinte
    io, input = novo_input
    io.chega("\e")
    assert_empty input.poll
    assert_equal %w[esc], input.poll.map(&:to_s)
  end

  # Console falso para o modo Windows: getch bloqueia até chegar uma tecla.
  class FakeConsole
    def initialize = @fila = Thread::Queue.new
    def chega(tecla) = @fila << tecla
    def getch = @fila.pop
  end

  def test_modo_thread_usado_no_windows
    console = FakeConsole.new
    input = Arcade::Core::Input.new(io: console, threaded: true)
    console.chega('x')
    events = []
    50.times do
      events.concat(input.poll)
      break unless events.empty?

      sleep 0.01
    end
    assert_equal %w[x], events.map(&:to_s)
  ensure
    input&.close
  end
end

class ThemeTest < Minitest::Test
  Theme = Arcade::UI::Theme

  def test_no_color_desliga_cores
    assert_equal :none, Theme.detect({ 'NO_COLOR' => '1', 'COLORTERM' => 'truecolor' })
    theme = Theme.new(:none)
    refute_match(/38;|48;|\[3\d/, theme[:titulo])
    assert_equal "\e[7m", theme[:selecionado] # seleção continua visível
  end

  def test_truecolor_e_fallback_dezesseis_cores
    assert_equal :truecolor, Theme.detect({ 'COLORTERM' => 'truecolor' })
    assert_equal :ansi16, Theme.detect({})
    assert_includes Theme.new(:truecolor)[:ok], '38;2;'
    assert_match(/\e\[1;92m/, Theme.new(:ansi16)[:ok])
    assert_includes Theme.new(:ansi16)[:selecionado], '43'
  end

  def test_configuracao_forca_modo
    assert_equal :ansi16, Theme.detect({ 'COLORTERM' => 'truecolor' }, '16')
    assert_equal :none, Theme.detect({}, 'nenhuma')
  end
end

class I18nTest < Minitest::Test
  def test_ingles_tem_todas_as_chaves
    i18n = Arcade::UI::I18n.new
    faltando = i18n.chaves('pt-BR') - i18n.chaves('en')
    assert_empty faltando, "faltam em en: #{faltando.join(', ')}"
  end

  def test_interpolacao_e_fallback
    assert_equal 'Olá, Ana!', Arcade::UI::I18n.new.t(:ola, nome: 'Ana')
    assert_equal 'Hi, Ana!', Arcade::UI::I18n.new('en').t(:ola, nome: 'Ana')
    assert_equal 'chave_inexistente', Arcade::UI::I18n.new.t(:chave_inexistente)
    assert_equal 'pt-BR', Arcade::UI::I18n.new('xx').idioma
  end
end

class WidgetsTest < Minitest::Test
  def test_menu_navega_e_pula_desabilitados
    menu = Arcade::UI::Menu.new([{ label: 'A', value: 1 }, { label: '-', value: 0, enabled: false },
                                 { label: 'B', value: 2 }])
    menu.handle(keys(:down).first)
    assert_equal 2, menu.selected.value
    menu.handle(keys(:down).first)
    assert_equal 1, menu.selected.value # dá a volta
    assert_equal [:select, 1], menu.handle(keys(:enter).first)
    assert_equal [:cancel], menu.handle(keys(:esc).first)
  end

  def test_campo_de_texto_filtra_e_limita
    field = Arcade::UI::TextField.new(max: 4, filter: /\A[0-9]\z/, mask: '*')
    keys('12a345').each { |k| field.handle(k) }
    assert_equal '1234', field.value
    assert_equal '****', field.display
    field.handle(keys(:backspace).first)
    assert_equal '123', field.value
  end

  def test_texto_trunca_sem_quebrar_emoji
    t = Arcade::UI::Text
    assert_equal 'ab…', t.truncate('abcdef', 3)
    assert t.width(t.truncate('🍒🍒🍒', 4)) <= 4
    assert_equal 'ACAO', t.normalize('ação')
  end
end
