# Win32API compatibility shim for RGSS1/2/3 games running under mkxp-z on iOS.
# Intercepts common Windows DLL calls (user32/kernel32) so scripts don't crash.

class Win32API
  def initialize(dll, func, import_types = [], export_type = 'V')
    @dll = dll.to_s.downcase
    @func = func.to_s
    @import_types = import_types
    @export_type = export_type
  end

  def call(*args)
    case @func
    when 'GetAsyncKeyState', 'GetKeyState'
      0
    when 'GetKeyboardState'
      0
    when 'MessageBox', 'MessageBoxA', 'MessageBoxW'
      puts "[Win32API MessageBox] #{args[1]}"
      1
    when 'GetTickCount'
      (Time.now.to_f * 1000).to_i & 0xFFFFFFFF
    else
      @export_type.to_s.upcase == 'P' ? '' : 0
    end
  end

  alias Call call
end
