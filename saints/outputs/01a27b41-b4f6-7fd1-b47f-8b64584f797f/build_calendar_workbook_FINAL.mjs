import fs from "node:fs/promises";
import path from "node:path";
import { SpreadsheetFile, Workbook } from "@oai/artifact-tool";

const root = "D:/Desktop/Godot/knight/saints";
const outputDir = "D:/Desktop/Godot/knight/saints/outputs/01a27b41-b4f6-7fd1-b47f-8b64584f797f";
const csvPath = path.join(root, "saints_calendar_by_day_366_FINAL.csv");
const outputPath = path.join(root, "saints_calendar_by_day_366_FINAL.xlsx");

const csvText = (await fs.readFile(csvPath, "utf8")).replace(/^\uFEFF/, "");
const imported = await Workbook.fromCSV(csvText, { sheetName: "Imported" });
const importedValues = imported.worksheets.getItem("Imported").getUsedRange().values;
if (importedValues.length !== 367) {
  throw new Error(`Expected header plus 366 calendar rows, got ${importedValues.length}`);
}
const rawHeaders = importedValues[0].map((value) => String(value ?? ""));
const rawRows = importedValues.slice(1).map((row) => rawHeaders.map((_, index) => row[index] ?? ""));
const index = Object.fromEntries(rawHeaders.map((name, position) => [name, position]));
const col = (name) => {
  if (!(name in index)) throw new Error(`Required CSV field is missing: ${name}`);
  return index[name];
};

const workbook = Workbook.create({ defaultFont: "Helvetica Neue" });
workbook.calculationSettings = {
  ...workbook.calculationSettings,
  mode: "autoNoTable",
  iterate: true,
  iterateCount: 100,
  iterateDelta: 0.001,
};

function columnName(oneBased) {
  let value = oneBased;
  let result = "";
  while (value > 0) {
    const remainder = (value - 1) % 26;
    result = String.fromCharCode(65 + remainder) + result;
    value = Math.floor((value - 1) / 26);
  }
  return result;
}

function setupSheet(sheet, title, subtitle, headers, rows, tableName, widths) {
  const firstColumn = 2;
  const lastColumn = firstColumn + headers.length - 1;
  const lastColumnName = columnName(lastColumn);
  const lastRow = 5 + rows.length;
  sheet.showGridLines = false;
  sheet.getRange("B2").values = [[title]];
  sheet.getRange("B3").values = [[subtitle]];
  sheet.getRange(`B2:${lastColumnName}2`).format = {
    font: { name: "Helvetica Neue", size: 15, bold: true, color: "#26352B" },
    verticalAlignment: "center",
    borders: { bottom: { style: "thin", color: "#A8B4AA" } },
  };
  sheet.getRange(`B3:${lastColumnName}3`).format = {
    font: { name: "Helvetica Neue", size: 9, color: "#68736A" },
    verticalAlignment: "center",
    wrapText: true,
  };
  sheet.getRange("A1:A500").format.columnWidth = 2.8;
  const matrix = [headers, ...rows];
  sheet.getRangeByIndexes(4, firstColumn - 1, matrix.length, headers.length).values = matrix;
  const table = sheet.tables.add(`B5:${lastColumnName}${lastRow}`, true, tableName);
  table.showFilterButton = true;
  try { table.style = "TableStyleLight1"; } catch {}
  sheet.getRange(`B5:${lastColumnName}${lastRow}`).format = {
    font: { name: "Helvetica Neue", size: 10, color: "#202820" },
    verticalAlignment: "top",
    borders: { insideHorizontal: { style: "thin", color: "#E2E7E2" } },
  };
  sheet.getRange(`B5:${lastColumnName}5`).format = {
    fill: "#46584B",
    font: { name: "Helvetica Neue", size: 10, bold: true, color: "#FFFFFF" },
    horizontalAlignment: "center",
    verticalAlignment: "center",
    wrapText: true,
  };
  sheet.getRange(`B6:${lastColumnName}${lastRow}`).format.wrapText = true;
  sheet.getRange(`B5:${lastColumnName}${lastRow}`).format.rowHeight = 16;
  for (let position = 0; position < headers.length; position++) {
    sheet.getRange(`${columnName(firstColumn + position)}1:${columnName(firstColumn + position)}${lastRow}`).format.columnWidth = widths[position] ?? 22;
  }
  sheet.getRange(`B6:${lastColumnName}${lastRow}`).format.autofitRows();
  sheet.freezePanes.freezeRows(5);
  sheet.printLayout = { ...sheet.printLayout, orientation: "landscape", fitToPage: true, fitToWidth: 1, fitToHeight: 0 };
}

const calendarFields = [
  ["Day #", "calendar_day_number", 9],
  ["Calendar Day", "calendar_day", 18],
  ["Saint", "canonical_name", 22],
  ["Catalog Record", "primary_saint_name", 38],
  ["Saint ID", "primary_saint_id", 18],
  ["Born", "birth", 11],
  ["Died", "death", 11],
  ["Feast-day Assignment", "feast_day_assignment", 26],
  ["Catalog Feast Day", "catalog_feast_day", 20],
  ["Patron Saint Of", "patron_of", 32],
  ["Research Status", "patronage_research_status", 36],
  ["Confidence", "patronage_confidence", 14],
  ["Patronage Source", "patronage_source_url", 60],
  ["Feast-day Source", "feast_assignment_source_url", 60],
  ["Assignment Notes", "patronage_research_notes", 62],
];
const calendarRows = rawRows.map((row) => calendarFields.map(([, field]) => {
  const value = row[col(field)];
  return field === "calendar_day_number" ? (Number(value) || "") : value;
}));
const unresolved = rawRows.filter((row) => !String(row[col("patron_of")] ?? "").trim()).length;
const replacements = rawRows.filter((row) => String(row[col("patronage_research_status")] ?? "") === "replaced_with_same_day_supported_saint").length;
const supported = rawRows.length - unresolved;
const calendar = workbook.worksheets.add("Calendar");
setupSheet(
  calendar,
  "Daily Patron Saints",
  `${rawRows.length} calendar days · ${supported} sourced patronages · ${replacements} same-day replacements · ${unresolved} unresolved`,
  calendarFields.map(([label]) => label),
  calendarRows,
  "DailyPatronageTable",
  calendarFields.map(([, , width]) => width),
);

const fieldLabels = {
  calendar_day_number: "Calendar Day Number",
  calendar_day: "Calendar Day",
  canonical_name: "Canonical Name",
  normalized_name_key: "Normalized Name Key",
  primary_saint_id: "Primary Saint ID",
  primary_saint_name: "Catalog Saint Name",
  record_status: "Record Status",
  gender: "Gender",
  gender_evidence: "Gender Evidence",
  pre_1500_evidence: "Pre-1500 Evidence",
  birth: "Birth Year / Date",
  death: "Death Year / Date",
  description: "Description",
  feast_day_assignment: "Feast-day Assignment",
  feast_assignment_source_type: "Feast Assignment Source Type",
  feast_assignment_source_url: "Feast Assignment Source URL",
  catalog_feast_day: "Catalog Feast Day",
  catalog_record_url: "Catalog Record URL",
  calendar_observance: "Calendar Observance",
  patron_of: "Patron Saint Of",
  patronage_source_url: "Patronage Source URL",
  source_name_variants: "Source Name Variants",
  assignment_notes: "Assignment Notes",
  selection_method: "Selection Method",
  selection_score: "Selection Score",
  patronage_source_type: "Patronage Source Type",
  patronage_confidence: "Patronage Confidence",
  patronage_research_status: "Patronage Research Status",
  patronage_research_notes: "Patronage Research Notes",
  replaced_original_saint_id: "Replaced Original Saint ID",
  replaced_original_name: "Replaced Original Name",
};
const fullHeaders = rawHeaders.map((field) => fieldLabels[field] ?? field);
const fullData = workbook.worksheets.add("Full Data");
const fullRows = rawRows.map((row) => row.map((value, position) => {
  const field = rawHeaders[position];
  return ["calendar_day_number", "selection_score"].includes(field)
    ? (Number(value) || "")
    : value;
}));
const fullWidths = rawHeaders.map((field) => {
  if (field.includes("url")) return 56;
  if (["description", "assignment_notes", "patronage_research_notes"].includes(field)) return 68;
  if (["canonical_name", "primary_saint_name", "patron_of", "source_name_variants"].includes(field)) return 30;
  if (field.includes("status") || field.includes("method") || field.includes("evidence")) return 34;
  if (field.includes("day")) return 19;
  return 18;
});
setupSheet(fullData, "Complete Calendar Records", "All source and selection fields retained from the final CSV.", fullHeaders, fullRows, "FullCalendarDataTable", fullWidths);

workbook.recalculate();
for (const sheet of [calendar, fullData]) {
  const preview = await workbook.render({ sheetName: sheet.name, range: "A1:O22", scale: 1, format: "png" });
  await fs.writeFile(path.join(outputDir, `${sheet.name.toLowerCase().replace(/\s+/g, "_")}_preview.png`), new Uint8Array(await preview.arrayBuffer()));
}
const xlsx = await SpreadsheetFile.exportXlsx(workbook);
await xlsx.save(outputPath);
console.log(`Saved ${outputPath} with ${rawRows.length} days, ${supported} sourced patronages, ${replacements} replacements, and ${unresolved} unresolved days.`);
