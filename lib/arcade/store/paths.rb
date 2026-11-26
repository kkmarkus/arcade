# frozen_string_literal: true

module Arcade
  module Store
    # Onde os dados ficam:
    #   Linux/macOS: $XDG_DATA_HOME/arcade ou ~/.local/share/arcade
    #   Windows:     %APPDATA%\arcade
    #   Testes:      $ARCADE_DATA_DIR (tem prioridade)
    module Paths
      module_function

      def data_dir(env: ENV, windows: Gem.win_platform?, home: Dir.home)
        return env['ARCADE_DATA_DIR'] if present?(env['ARCADE_DATA_DIR'])

        if windows
          base = present?(env['APPDATA']) ? env['APPDATA'] : File.join(home, 'AppData', 'Roaming')
          return File.join(base, 'arcade')
        end

        base = present?(env['XDG_DATA_HOME']) ? env['XDG_DATA_HOME'] : File.join(home, '.local', 'share')
        File.join(base, 'arcade')
      end

      def present?(value) = !value.nil? && !value.strip.empty?
    end
  end
end
