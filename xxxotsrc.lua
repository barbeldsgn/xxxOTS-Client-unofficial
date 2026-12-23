if os.getenv("XXXOTS_CLEAN") == "1" then
  g_logger.info('[BarbelMods] Tryb czystego klienta (PPM) - pominieto.')
  return
end

dofile('/mods/barbel_mods/loader.lua')
