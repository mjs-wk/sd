/**
 * 機車調度管理系統 — Google 試算表後端同步腳本（Google Apps Script · 含多人排隊鎖與版本防覆蓋）
 *
 * 使用步驟：
 * 1. 新建或開啟您的 Google 試算表。
 * 2. 點選上方選單「擴充功能 → Apps Script」，將此程式碼完整貼上並存檔。
 * 3. 確認下方 ACCESS_TOKEN 與網頁設定的密碼一致。
 * 4. 首次部署：右上角「部署 → 新增部署作業 → 網頁應用程式 → 執行身分：我 → 誰可以存取：所有人」。
 *    更新部署：右上角「部署 → 管理部署作業 → 鉛筆編輯 → 版本選『新版本』→ 部署」（網址不會變！）。
 */

const ACCESS_TOKEN = 'scooter2026'; // 建議改成您公司專屬密碼

const SHEET_NAMES = {
  scooters: '機車清單',
  officers: '開單人員',
  areas: '區域路段',
  roster: '週排班表',
  config: '系統設定',
  assignments: '最新配車結果',
  history: '歷史配車紀錄',
};

function _jsonResponse(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

function _verifyToken(token) {
  return !ACCESS_TOKEN || token === ACCESS_TOKEN;
}

function _getOrCreateSheet(ss, name, headers) {
  let sheet = ss.getSheetByName(name);
  if (!sheet) {
    sheet = ss.insertSheet(name);
  }
  if (sheet.getLastRow() === 0 && headers && headers.length > 0) {
    sheet.appendRow(headers);
    sheet.getRange(1, 1, 1, headers.length).setFontWeight('bold').setBackground('#e8f1fd');
  }
  return sheet;
}

function _sheetToObjects(sheet) {
  if (!sheet || sheet.getLastRow() < 2) return [];
  const values = sheet.getDataRange().getValues();
  const headers = values[0].map((h) => String(h).trim());
  const rows = [];
  const tz = Session.getScriptTimeZone();
  for (let i = 1; i < values.length; i++) {
    const row = values[i];
    if (row.every((cell) => cell === '' || cell === null)) continue;
    const obj = {};
    for (let j = 0; j < headers.length; j++) {
      const cell = row[j];
      if (cell instanceof Date) {
        obj[headers[j]] = Utilities.formatDate(cell, tz, 'yyyy-MM-dd');
      } else {
        obj[headers[j]] = cell;
      }
    }
    rows.push(obj);
  }
  return rows;
}

function _writeObjectsToSheet(ss, name, headers, rows) {
  const sheet = _getOrCreateSheet(ss, name, headers);
  sheet.clearContents();
  const data = [headers];
  for (const r of rows) {
    data.push(headers.map((h) => (r[h] !== undefined && r[h] !== null ? r[h] : '')));
  }
  sheet.getRange(1, 1, data.length, headers.length).setValues(data);
  sheet.getRange(1, 1, 1, headers.length).setFontWeight('bold').setBackground('#e8f1fd');
  sheet.setFrozenRows(1);
}

function _readConfigMap(ss) {
  const configSheet = ss.getSheetByName(SHEET_NAMES.config);
  const configRows = _sheetToObjects(configSheet);
  const configMap = {};
  for (const c of configRows) {
    configMap[String(c.key)] = c.value;
  }
  return configMap;
}

function _getServerVersionInfo(ss) {
  const scootersSheet = ss.getSheetByName(SHEET_NAMES.scooters);
  if (!scootersSheet || scootersSheet.getLastRow() < 2) {
    return { version: 0, updatedAt: '' };
  }
  const cfg = _readConfigMap(ss);
  const v = parseInt(cfg.dataVersion, 10);
  return {
    version: isNaN(v) ? 1 : v,
    updatedAt: cfg.lastUpdatedAt ? String(cfg.lastUpdatedAt) : '',
  };
}

/**
 * 讀取整份試算表資料：GET ?token=xxx
 */
function doGet(e) {
  try {
    const token = (e && e.parameter && e.parameter.token) ? String(e.parameter.token) : '';
    if (!_verifyToken(token)) {
      return _jsonResponse({ ok: false, error: '通行密碼錯誤，請檢查雲端設定' });
    }

    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const scootersSheet = ss.getSheetByName(SHEET_NAMES.scooters);
    const officersSheet = ss.getSheetByName(SHEET_NAMES.officers);
    const areasSheet = ss.getSheetByName(SHEET_NAMES.areas);
    const rosterSheet = ss.getSheetByName(SHEET_NAMES.roster);
    const historySheet = ss.getSheetByName(SHEET_NAMES.history);

    if (!scootersSheet || scootersSheet.getLastRow() < 2) {
      return _jsonResponse({
        ok: true,
        empty: true,
        version: 0,
        message: '試算表尚無資料，請先從系統點擊「上傳目前資料到試算表」進行初始化。',
      });
    }

    const configMap = _readConfigMap(ss);
    const verInfo = _getServerVersionInfo(ss);

    return _jsonResponse({
      ok: true,
      empty: false,
      version: verInfo.version,
      updatedAt: verInfo.updatedAt || new Date().toISOString(),
      data: {
        scooters: _sheetToObjects(scootersSheet),
        officers: _sheetToObjects(officersSheet),
        areas: _sheetToObjects(areasSheet),
        roster: _sheetToObjects(rosterSheet),
        config: configMap,
        history: _sheetToObjects(historySheet),
      },
    });
  } catch (err) {
    return _jsonResponse({ ok: false, error: String(err) });
  }
}

/**
 * 寫回整份試算表資料（含 LockService 寫入排隊鎖 ＋ 版本號防覆蓋保護）
 * POST text/plain JSON { token, expectedVersion, force, data: { ... } }
 */
function doPost(e) {
  const lock = LockService.getScriptLock();
  const acquired = lock.tryLock(15000); // 多人同時按儲存時最多排隊等待 15 秒
  if (!acquired) {
    return _jsonResponse({
      ok: false,
      error: '目前有其他同事正在儲存資料，系統忙碌中，請 3 秒後再試一次。',
    });
  }

  try {
    const raw = (e && e.postData && e.postData.contents) ? e.postData.contents : '{}';
    const payload = JSON.parse(raw);
    if (!_verifyToken(String(payload.token || ''))) {
      return _jsonResponse({ ok: false, error: '通行密碼錯誤，拒絕寫入' });
    }

    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const verInfo = _getServerVersionInfo(ss);
    const force = Boolean(payload.force);
    const expectedVersion = (payload.expectedVersion !== undefined && payload.expectedVersion !== null)
      ? parseInt(payload.expectedVersion, 10)
      : -1;

    // 樂觀鎖防覆蓋檢查：若雲端已有資料且版本號不一致，攔截寫入並提示先載入最新版
    if (!force && verInfo.version > 0 && expectedVersion !== verInfo.version) {
      return _jsonResponse({
        ok: false,
        conflict: true,
        serverVersion: verInfo.version,
        serverUpdatedAt: verInfo.updatedAt,
        error: '雲端資料已被其他同事更新（雲端版本 v' + verInfo.version + '，您目前為 v' + (isNaN(expectedVersion) ? 0 : expectedVersion) + '）。為避免覆蓋同事的修改，請先「從試算表載入」最新版！',
      });
    }

    const nextVersion = verInfo.version + 1;
    const nowIso = Utilities.formatDate(new Date(), Session.getScriptTimeZone(), 'yyyy-MM-dd HH:mm:ss');
    const data = payload.data || {};

    if (Array.isArray(data.scooters)) {
      _writeObjectsToSheet(
        ss,
        SHEET_NAMES.scooters,
        ['id', 'plateNumber', 'modelType', 'batteryBars', 'monthlyMileageKm', 'monthlyQuotaKm', 'totalOdometerKm', 'status', 'note'],
        data.scooters
      );
    }

    if (Array.isArray(data.officers)) {
      _writeObjectsToSheet(
        ss,
        SHEET_NAMES.officers,
        ['id', 'employeeNo', 'name', 'mileageFactor', 'defaultAreaId', 'isActive', 'usesOwnScooter'],
        data.officers
      );
    }

    if (Array.isArray(data.areas)) {
      _writeObjectsToSheet(
        ss,
        SHEET_NAMES.areas,
        ['id', 'code', 'name', 'district', 'distanceFromCompanyKm', 'basePatrolKm', 'routes'],
        data.areas
      );
    }

    if (Array.isArray(data.roster)) {
      _writeObjectsToSheet(
        ss,
        SHEET_NAMES.roster,
        ['weekStart', 'officerId', 'officerName', 'day0', 'day1', 'day2', 'day3', 'day4', 'day5', 'day6'],
        data.roster
      );
    }

    const cfgObj = (data.config && typeof data.config === 'object') ? Object.assign({}, data.config) : {};
    cfgObj.dataVersion = nextVersion;
    cfgObj.lastUpdatedAt = nowIso;
    const cfgRows = Object.keys(cfgObj).map((k) => ({ key: k, value: cfgObj[k] }));
    _writeObjectsToSheet(ss, SHEET_NAMES.config, ['key', 'value'], cfgRows);

    if (Array.isArray(data.assignments)) {
      _writeObjectsToSheet(
        ss,
        SHEET_NAMES.assignments,
        ['date', 'weekday', 'officerNo', 'officerName', 'areaCode', 'areaName', 'distanceKm', 'plateNumber', 'model', 'batteryBars', 'estimatedDailyKm', 'projectedMonthlyKm', 'matchReason', 'warnings'],
        data.assignments
      );
    }

    if (Array.isArray(data.history)) {
      _writeObjectsToSheet(
        ss,
        SHEET_NAMES.history,
        ['date', 'weekStart', 'weekday', 'officerId', 'officerNo', 'officerName', 'areaId', 'areaCode', 'areaName', 'distanceKm', 'scooterId', 'plateNumber', 'model', 'estimatedDailyKm', 'actualKm', 'endBatteryBars', 'isOwnScooter'],
        data.history
      );
    }

    SpreadsheetApp.flush();

    return _jsonResponse({
      ok: true,
      version: nextVersion,
      updatedAt: nowIso,
      message: '已成功同步寫入 Google 試算表（雲端版本 v' + nextVersion + '）',
    });
  } catch (err) {
    return _jsonResponse({ ok: false, error: String(err) });
  } finally {
    lock.releaseLock();
  }
}
