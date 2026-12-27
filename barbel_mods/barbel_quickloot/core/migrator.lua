-- Jednorazowa, idempotentna migracja plikow /settings/*_containers.json do global_loot_list.json

local M = {}

local SETTINGS_DIR = '/settings'

local function extractBaseName(entry)
  if type(entry) ~= 'string' then
    return ''
  end
  return entry:match('([^/\\]+)$') or entry
end

local function listLegacyContainerFiles()
  if not g_resources.directoryExists(SETTINGS_DIR) then
    return {}
  end

  local ok, entries = pcall(g_resources.listDirectoryFiles, SETTINGS_DIR)
  if not ok or type(entries) ~= 'table' then
    g_logger.warning('[BarbelQuickLoot] Nie udalo sie przeskanowac /settings: ' .. tostring(entries))
    return {}
  end

  local files = {}
  for i = 1, #entries do
    local name = extractBaseName(entries[i])
    if name:match('^.+_containers%.json$') then
      files[#files + 1] = name
    end
  end
  table.sort(files)
  return files
end

local function appendUniqueItems(target, seen, source)
  if type(source) ~= 'table' then
    return
  end
  for i = 1, #source do
    local id = source[i]
    if type(id) == 'number' and id > 0 and id == math.floor(id) and not seen[id] then
      seen[id] = true
      target[#target + 1] = id
    end
  end
end

-- Wczytuje istniejacy global_loot_list.json albo jednorazowo scala pliki *_containers.json z backupem.
function M.loadOrMigrate(store)
  if store.hasPersistedFile() then
    local existing, err = store.load()
    if existing then
      if not existing.migrated then
        existing.migrated = true
        local okSave, saveErr = store.save(existing)
        if not okSave then
          g_logger.warning('[BarbelQuickLoot] Nie udalo sie zaktualizowac flagi migracji: ' .. tostring(saveErr))
        end
      end
      return existing, nil
    end
    g_logger.error('[BarbelQuickLoot] Istniejacy plik global_loot_list.json jest uszkodzony: ' .. tostring(err))
  end

  local legacyFiles = listLegacyContainerFiles()
  local skipped = {}
  local accepted = {}
  local seenSkipped = {}
  local seenAccepted = {}
  local mergedFiles = {}
  local filterVotes = { [1] = 0, [2] = 0 }

  if #legacyFiles > 0 then
    local okBakDir, bakDirErr = store.ensureBackupDirectory()
    if not okBakDir then
      g_logger.warning('[BarbelQuickLoot] Nie udalo sie utworzyc katalogu backupu: ' .. tostring(bakDirErr))
    end

    for i = 1, #legacyFiles do
      local fileName = legacyFiles[i]
      local srcPath = SETTINGS_DIR .. '/' .. fileName
      local okRead, rawContent = pcall(g_resources.readFileContents, srcPath)

      if okRead and type(rawContent) == 'string' and rawContent ~= '' then
        -- Kopia 1:1 przed scaleniem (oryginalow w /settings/ nie modyfikujemy)
        if okBakDir then
          local bakPath = store.BACKUP_DIR .. '/' .. fileName
          local okWriteBak, bakErr = pcall(g_resources.writeFileContents, bakPath, rawContent)
          if not okWriteBak then
            g_logger.warning('[BarbelQuickLoot] Blad zapisu kopii ' .. fileName .. ': ' .. tostring(bakErr))
          end
        end

        local okDec, decoded = pcall(json.decode, rawContent)
        if okDec and type(decoded) == 'table' then
          mergedFiles[#mergedFiles + 1] = fileName

          local f = store.normalizeFilter(decoded.filter)
          filterVotes[f] = filterVotes[f] + 1

          if type(decoded.loots) == 'table' then
            local list1 = decoded.loots[1] or decoded.loots['1']
            local list2 = decoded.loots[2] or decoded.loots['2']
            appendUniqueItems(skipped, seenSkipped, list1)
            appendUniqueItems(accepted, seenAccepted, list2)
          end
        else
          g_logger.warning('[BarbelQuickLoot] Pominieto uszkodzony plik migracji: ' .. fileName)
        end
      end
    end
  end

  table.sort(skipped)
  table.sort(accepted)

  local chosenFilter = 1
  if filterVotes[2] > filterVotes[1] then
    chosenFilter = 2
  end

  local globalData = {
    version = 1,
    migrated = true,
    filter = chosenFilter,
    loots = {
      skipped = skipped,
      accepted = accepted,
    },
    meta = {
      mergedFiles = mergedFiles,
      mergedAt = os.time(),
      backupDir = store.BACKUP_DIR,
    },
  }

  local okSave, saveErr = store.save(globalData)
  if not okSave then
    g_logger.error('[BarbelQuickLoot] Blad zapisu po migracji: ' .. tostring(saveErr))
    return globalData, saveErr
  end

  g_logger.info(string.format(
    '[BarbelQuickLoot] Migracja zakonczona: scalono %d plikow (Skipped: %d, Accepted: %d, tryb: %s). Backup: %s',
    #mergedFiles,
    #skipped,
    #accepted,
    chosenFilter == 2 and 'Accepted' or 'Skipped',
    store.BACKUP_DIR
  ))

  return globalData, nil
end

return M
