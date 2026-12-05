/**
 * 機車調度管理系統 — Google 試算表後端同步腳本（Google Apps Script）
 *
 * 使用步驟：
 * 1. 新建一份空白 Google 試算表。
 * 2. 點選上方選單「擴充功能 → Apps Script」，刪除原本內容並整份貼上此程式碼，按儲存。
 * 3. 修改下方 ACCESS_TOKEN 為您公司自訂的通行密碼（例如 'company2026'）。
 * 4. 點選右上角「部署 → 新增部署作業」：
 *    - 類型：網頁應用程式
 *    - 執行身分：我
 *    - 誰可以存取：所有人（由程式內部的 ACCESS_TOKEN 密碼保護資料）
 * 5. 複製部署完成後的「網頁應用程式網址」，貼到機車調度系統的「雲端同步設定」即可！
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
    const configSheet = ss.getSheetByName(SHEET_NAMES.config);
    const historySheet = ss.getSheetByName(SHEET_NAMES.history);

    if (!scootersSheet || scootersSheet.getLastRow() < 2) {
      return _jsonResponse({
        ok: true,
        empty: true,
        message: '試算表尚無資料，請先從系統點擊「上傳目前資料到試算表」進行初始化。',
      });
    }

    const configRows = _sheetToObjects(configSheet);
    const configMap = {};
    for (const c of configRows) {
      configMap[String(c.key)] = c.value;
    }

    return _jsonResponse({
      ok: true,
      empty: false,
      updatedAt: new Date().toISOString(),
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
 * 寫回整份試算表資料：POST text/plain JSON { token, data: { scooters, officers, areas, roster, config, assignments } }
 */
function doPost(e) {
  try {
    const raw = (e && e.postData && e.postData.contents) ? e.postData.contents : '{}';
    const payload = JSON.parse(raw);
    if (!_verifyToken(String(payload.token || ''))) {
      return _jsonResponse({ ok: false, error: '通行密碼錯誤，拒絕寫入' });
    }

    const data = payload.data || {};
    const ss = SpreadsheetApp.getActiveSpreadsheet();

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
        ['id', 'code', 'name', 'district', 'distanceFromCompanyKm', 'basePatrolKm'],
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

    if (data.config && typeof data.config === 'object') {
      const cfgRows = Object.keys(data.config).map((k) => ({ key: k, value: data.config[k] }));
      _writeObjectsToSheet(ss, SHEET_NAMES.config, ['key', 'value'], cfgRows);
    }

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

    return _jsonResponse({
      ok: true,
      updatedAt: new Date().toISOString(),
      message: '已成功同步寫入 Google 試算表',
    });
  } catch (err) {
    return _jsonResponse({ ok: false, error: String(err) });
  }
}
