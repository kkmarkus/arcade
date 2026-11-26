# frozen_string_literal: true

require_relative 'arcade/version'
require_relative 'arcade/economy'
require_relative 'arcade/core/key_parser'
require_relative 'arcade/core/input'
require_relative 'arcade/core/clock'
require_relative 'arcade/core/scene'
require_relative 'arcade/core/scene_manager'
require_relative 'arcade/core/terminal'
require_relative 'arcade/core/context'
require_relative 'arcade/core/game'
require_relative 'arcade/core/sessao_aposta'
require_relative 'arcade/core/app'
require_relative 'arcade/ui/text'
require_relative 'arcade/ui/canvas'
require_relative 'arcade/ui/theme'
require_relative 'arcade/ui/widgets'
require_relative 'arcade/ui/layout'
require_relative 'arcade/ui/animation'
require_relative 'arcade/ui/i18n'
require_relative 'arcade/store/paths'
require_relative 'arcade/store/banco'
require_relative 'arcade/ui/screens/base'
require_relative 'arcade/ui/screens/dialogs'
require_relative 'arcade/ui/screens/partida'
require_relative 'arcade/ui/screens/menu_principal'
require_relative 'arcade/ui/screens/login'

# Jogos: cada arquivo em games/*.rb ou games/<jogo>/jogo.rb se registra sozinho.
(Dir[File.join(__dir__, 'arcade/games/*.rb')] + Dir[File.join(__dir__, 'arcade/games/*/jogo.rb')]).sort.each do |f|
  require f
end

module Arcade
  DATA_DIR = File.expand_path('../data', __dir__)

  module_function

  # Monta as dependências e roda o arcade no terminal.
  def run(env: ENV)
    banco = Store::Banco.abrir(Store::Paths.data_dir(env: env))
    terminal = Core::Terminal.new
    clock = Core::Clock.new(tick_rate: 60)
    ctx = Core::Context.new(
      banco: banco,
      theme: UI::Theme.new(UI::Theme.detect(env, banco.config['cores'])),
      i18n: UI::I18n.new(banco.config['idioma']),
      terminal: terminal, clock: clock
    )
    app = Core::App.new(terminal: terminal, input: Core::Input.new, clock: clock, ctx: ctx)
    app.run(UI::Screens::Login.new(ctx))
  end
end
