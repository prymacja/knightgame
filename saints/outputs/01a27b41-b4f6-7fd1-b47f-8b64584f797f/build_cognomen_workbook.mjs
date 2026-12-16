import fs from "node:fs/promises";
import path from "node:path";
import { SpreadsheetFile, Workbook } from "@oai/artifact-tool";

const outputDir = path.dirname(new URL(import.meta.url).pathname).replace(/^\//, "");
const researchDir = "D:/Desktop/Godot/knight/saints/research";
const outputPath = path.join(outputDir, "cognomen_categories_FINAL.xlsx");

async function loadCsv(pathname, sheetName) {
  const csvText = await fs.readFile(pathname, "utf8");
  const book = await Workbook.fromCSV(csvText, { sheetName });
  const sheet = book.worksheets.getItem(sheetName);
  return sheet.getUsedRange().values;
}

const sourceRows = await loadCsv(path.join(researchDir, "cognomens_categorized.csv"), "Imported");
const sourceIndexRows = await loadCsv(path.join(researchDir, "cognomen_sources.csv"), "ImportedSources");
if (sourceRows.length < 2) throw new Error("Cognomen source data is empty");

const workbook = Workbook.create({ defaultFont: "Helvetica Neue" });
workbook.calculationSettings = {
  ...workbook.calculationSettings,
  mode: "autoNoTable",
  iterate: true,
  iterateCount: 100,
  iterateDelta: 0.001,
};

function prepareSheet(sheet, title, lastColumn) {
  sheet.showGridLines = false;
  sheet.getRange("B2").values = [[title]];
  sheet.getRange("B3").values = [[sheet.name]];
  sheet.getRange(`B2:${lastColumn}2`).format = {
    font: { name: "Helvetica Neue", size: 14, bold: true, color: "#26352B" },
    verticalAlignment: "center",
    borders: { bottom: { style: "thin", color: "#A8B4AA" } },
  };
  sheet.getRange(`B3:${lastColumn}3`).format = {
    font: { name: "Helvetica Neue", size: 9, color: "#68736A" },
    verticalAlignment: "center",
  };
  sheet.getRange("A1:A500").format.columnWidth = 2.83203125;
  sheet.getRange("B1:B500").format.columnWidth = 28;
}

const cognomens = workbook.worksheets.add("Cognomens");
const cognomenHeaders = sourceRows[0];
const cognomenData = sourceRows.slice(1).map((row) => row.slice(0, 5));
prepareSheet(cognomens, "Cognomen categories", "F");
const cognomenMatrix = [cognomenHeaders, ...cognomenData];
const cognomenLastRow = 5 + cognomenData.length;
cognomens.getRangeByIndexes(4, 1, cognomenMatrix.length, 5).values = cognomenMatrix;
const cognomenTable = cognomens.tables.add(`B5:F${cognomenLastRow}`, true, "CognomenTable");
cognomenTable.showFilterButton = true;
try { cognomenTable.style = "TableStyleLight1"; } catch {}
cognomens.getRange(`C1:C${cognomenLastRow}`).format.columnWidth = 19;
cognomens.getRange(`D1:D${cognomenLastRow}`).format.columnWidth = 72;
cognomens.getRange(`E1:E${cognomenLastRow}`).format.columnWidth = 25;
cognomens.getRange(`F1:F${cognomenLastRow}`).format.columnWidth = 42;
cognomens.getRange(`B5:F${cognomenLastRow}`).format = {
  font: { name: "Helvetica Neue", size: 10, color: "#202820" },
  verticalAlignment: "center",
  borders: { insideHorizontal: { style: "thin", color: "#E2E7E2" } },
};
cognomens.getRange(`B6:F${cognomenLastRow}`).format.wrapText = true;
cognomens.getRange(`B5:F5`).format = {
  fill: "#46584B",
  font: { name: "Helvetica Neue", size: 10, bold: true, color: "#FFFFFF" },
  horizontalAlignment: "center",
  verticalAlignment: "center",
  wrapText: true,
};
cognomens.getRange(`C6:C${cognomenLastRow}`).format.horizontalAlignment = "center";
cognomens.getRange(`B5:F${cognomenLastRow}`).format.rowHeight = 14;
for (let index = 0; index < cognomenData.length; index++) {
  const row = index + 6;
  const category = String(cognomenData[index][1] ?? "");
  if (category === "Generic") cognomens.getRange(`C${row}`).format.fill = "#EDF1F5";
  if (category === "Feature-based") cognomens.getRange(`C${row}`).format.fill = "#E9F1E8";
  if (category === "Reputation-based") cognomens.getRange(`C${row}`).format.fill = "#F4EEE5";
}
cognomens.getRange(`B6:F${cognomenLastRow}`).format.autofitRows();
cognomens.freezePanes.freezeRows(5);
cognomens.printLayout = { ...cognomens.printLayout, orientation: "landscape", fitToPage: true, fitToWidth: 1, fitToHeight: 0 };

const sources = workbook.worksheets.add("Sources");
prepareSheet(sources, "Source notes", "D");
const sourceHeaders = ["Source", "Relevance", "URL / document"];
const sourceData = sourceIndexRows.slice(1).map((row) => [row[0], row[1], row[2]]);
const sourceMatrix = [sourceHeaders, ...sourceData];
const sourceLastRow = 5 + sourceData.length;
sources.getRangeByIndexes(4, 1, sourceMatrix.length, 3).values = sourceMatrix;
const sourceTable = sources.tables.add(`B5:D${sourceLastRow}`, true, "SourceTable");
sourceTable.showFilterButton = true;
try { sourceTable.style = "TableStyleLight1"; } catch {}
sources.getRange(`C1:C${sourceLastRow}`).format.columnWidth = 76;
sources.getRange(`D1:D${sourceLastRow}`).format.columnWidth = 72;
sources.getRange(`B5:D${sourceLastRow}`).format = {
  font: { name: "Helvetica Neue", size: 10, color: "#202820" },
  verticalAlignment: "center",
  borders: { insideHorizontal: { style: "thin", color: "#E2E7E2" } },
};
sources.getRange(`B6:D${sourceLastRow}`).format.wrapText = true;
sources.getRange(`B5:D5`).format = {
  fill: "#46584B",
  font: { name: "Helvetica Neue", size: 10, bold: true, color: "#FFFFFF" },
  horizontalAlignment: "center",
  verticalAlignment: "center",
  wrapText: true,
};
sources.getRange(`B5:D${sourceLastRow}`).format.rowHeight = 14;
sources.getRange(`B6:D${sourceLastRow}`).format.autofitRows();
sources.freezePanes.freezeRows(5);
sources.printLayout = { ...sources.printLayout, orientation: "landscape", fitToPage: true, fitToWidth: 1, fitToHeight: 0 };

workbook.recalculate();
for (const sheet of [cognomens, sources]) {
  const preview = await workbook.render({ sheetName: sheet.name, autoCrop: "all", scale: 1, format: "png" });
  await fs.writeFile(path.join(outputDir, `${sheet.name.toLowerCase()}_preview.png`), new Uint8Array(await preview.arrayBuffer()));
}
const xlsx = await SpreadsheetFile.exportXlsx(workbook);
await xlsx.save(outputPath);
console.log(`Saved ${outputPath} with ${cognomenData.length} cognomens and ${sourceData.length} source notes`);
