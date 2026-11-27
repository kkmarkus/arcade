# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))
require 'minitest/autorun'
require 'tmpdir'
require 'stringio'
require 'arcade'

module TestHelpers
  Key = Arcade::Core::Key

  def keys(*names)
    names.flat_map do |n|
      case n
      when Symbol then [Key.named(n)]
      when String then n.each_char.map { |c| Key.char(c) }
      end
    end
  end

  def with_tmpdir(&)
    Dir.mktmpdir('arcade-test', &)
  end

  # Terminal falso: tamanho fixo, saída em StringIO.
  class FakeTerminal
    attr_reader :out
    attr_accessor :cols, :rows

    def initialize(cols = 80, rows = 24)
      @cols = cols
      @rows = rows
      @out = StringIO.new
    end

    def size = [@cols, @rows]
    def session = yield(self)
    def bell = nil
  end

  # Data fixa para todos os testes: nada pode depender do relógio nem do fuso horário
  # (o CI roda em UTC, que pode já estar no dia seguinte).
  HOJE = Date.new(2026, 11, 26)

  def abrir_banco(dir, hoje: HOJE) = Arcade::Store::Banco.abrir(dir, hoje: -> { hoje })

  def build_ctx(dir, hoje: HOJE, seed: 42)
    banco = Arcade::Store::Banco.abrir(dir, hoje: -> { hoje })
    Arcade::Core::Context.new(
      banco: banco,
      theme: Arcade::UI::Theme.new(:none),
      i18n: Arcade::UI::I18n.new('pt-BR'),
      terminal: FakeTerminal.new,
      clock: Arcade::Core::Clock.new(tick_rate: 60, now: -> { 0.0 }),
      rng_factory: -> { Random.new(seed) }
    )
  end

  def build_app(ctx)
    Arcade::Core::App.new(terminal: ctx.terminal, input: Object.new.tap { |o| def o.close = nil },
                          clock: ctx.clock, ctx: ctx)
  end

  # Avança o app: envia eventos e roda alguns ticks extras (animações).
  def press(app, *names, ticks: 1)
    app.step(keys(*names), ticks: ticks)
  end

  def screen(app) = app.canvas.plain_lines.join("\n")
end

Minitest::Test.include(TestHelpers)
