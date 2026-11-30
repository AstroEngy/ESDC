% test_report  Smoke tests for the ESDC report generation workflow.
%
% PURPOSE:
%   Verifies that the report generation pipeline produces correct output for
%   each supported format, handles error conditions correctly, enforces
%   session isolation, and does not alter the engineering results XML.
%
% USAGE:
%   Run from the ESDC repository root:
%     octave --eval "test_report; exit;"
%
%   Or from within Octave:
%     test_report
%
% TEST COVERAGE:
%   T01 — report_data_extract: valid session produces non-empty data
%   T02 — report_data_extract: required fields present and finite
%   T03 — ESDC_report with 'tex' format: .tex file written to session folder
%   T04 — ESDC_report with 'html' format: .html file written to session folder
%   T05 — ESDC_report with invalid format: error thrown with message
%   T06 — ESDC_report with missing session: error thrown with message
%   T07 — ESDC_report with negative session ID: error thrown
%   T08 — Session isolation: report for session A not written to session B
%   T09 — Reported headline values match XML source
%   T10 — Units and labels present in HTML output
%   T11 — LaTeX source contains required section headings
%   T12 — Figures written to correct session folder
%   T13 — report_compile_pdf: missing pdflatex returns actionable message
%   T14 — Generating report does not modify ESDC_best_candidates.xml

function test_report()

% ---- Setup ---------------------------------------------------------------
setup_paths();

SESSION_ID = 1;
out_dir    = fullfile('Output', num2str(SESSION_ID));
xml_path   = fullfile(out_dir, 'ESDC_best_candidates.xml');

if ~exist(xml_path, 'file')
  fprintf('[SKIP] Session %d results not found (%s). Run ESDC(%d) first.\n', ...
          SESSION_ID, xml_path, SESSION_ID);
  return;
end

pass = 0; fail = 0; skip = 0;

% ---- T01: data_extract returns ok and non-empty data --------------------
try
  [rdata, ok, msg] = report_data_extract(SESSION_ID);
  assert_true(ok, 'T01', sprintf('report_data_extract returned ok=false: %s', msg));
  assert_true(rdata.n_cases >= 1, 'T01', 'n_cases is 0');
  pass = pass + 1;
  fprintf('[PASS] T01 report_data_extract returns valid data\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T01 %s\n', ex.message);
end

% ---- T02: required fields present and finite ----------------------------
try
  [rdata, ok, ~] = report_data_extract(SESSION_ID);
  assert_true(ok, 'T02', 'data_extract failed');
  best = rdata.cases(1).candidates(1);
  assert_true(isfinite(best.c_e),    'T02', sprintf('c_e is not finite: %g', best.c_e));
  assert_true(isfinite(best.thrust), 'T02', sprintf('thrust is not finite: %g', best.thrust));
  assert_true(isfinite(rdata.cases(1).mission.mass), 'T02', 'mission.mass not finite');
  pass = pass + 1;
  fprintf('[PASS] T02 required fields present and finite\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T02 %s\n', ex.message);
end

% ---- T03: tex format produces .tex in session folder --------------------
try
  tex_path = fullfile(out_dir, ['ESDC_report_' num2str(SESSION_ID) '.tex']);
  if exist(tex_path, 'file'); delete(tex_path); end

  ESDC_report(SESSION_ID, 'tex');
  assert_true(exist(tex_path, 'file') == 2, 'T03', ...
    sprintf('ESDC_report_%d.tex not found at %s', SESSION_ID, tex_path));
  info = dir(tex_path);
  assert_true(info.bytes > 1000, 'T03', ...
    sprintf('ESDC_report_%d.tex too small (%d bytes).', SESSION_ID, info.bytes));
  pass = pass + 1;
  fprintf('[PASS] T03 tex format writes report.tex to session folder\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T03 %s\n', ex.message);
end

% ---- T04: html format produces .html in session folder ------------------
try
  html_path = fullfile(out_dir, ['ESDC_report_' num2str(SESSION_ID) '.html']);
  if exist(html_path, 'file'); delete(html_path); end

  ESDC_report(SESSION_ID, 'html');
  assert_true(exist(html_path, 'file') == 2, 'T04', ...
    sprintf('ESDC_report_%d.html not found at %s', SESSION_ID, html_path));
  info = dir(html_path);
  assert_true(info.bytes > 2000, 'T04', ...
    sprintf('ESDC_report_%d.html too small (%d bytes).', SESSION_ID, info.bytes));
  pass = pass + 1;
  fprintf('[PASS] T04 html format writes report.html to session folder\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T04 %s\n', ex.message);
end

% ---- T05: invalid format throws error with message ---------------------
try
  caught = false;
  try
    ESDC_report(SESSION_ID, 'docx');
  catch ex
    caught = true;
    assert_true(~isempty(strfind(ex.message, 'docx')) || ...
                ~isempty(strfind(ex.message, 'Unsupported')), 'T05', ...
      'Error message does not mention the invalid format or "Unsupported".');
  end
  assert_true(caught, 'T05', 'No error was thrown for unsupported format ''docx''.');
  pass = pass + 1;
  fprintf('[PASS] T05 invalid format throws actionable error\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T05 %s\n', ex.message);
end

% ---- T06: missing session throws error with message --------------------
try
  bogus_id = 999999;
  caught = false;
  try
    ESDC_report(bogus_id, 'tex');
  catch ex
    caught = true;
    assert_true(~isempty(strfind(ex.message, num2str(bogus_id))) || ...
                ~isempty(strfind(ex.message, 'not found')), 'T06', ...
      'Error message does not mention the missing session or ''not found''.');
  end
  assert_true(caught, 'T06', 'No error thrown for missing session.');
  pass = pass + 1;
  fprintf('[PASS] T06 missing session throws actionable error\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T06 %s\n', ex.message);
end

% ---- T07: negative session ID throws error ------------------------------
try
  caught = false;
  try
    ESDC_report(-1, 'tex');
  catch ex
    caught = true;
  end
  assert_true(caught, 'T07', 'No error thrown for negative session ID.');
  pass = pass + 1;
  fprintf('[PASS] T07 negative session ID throws error\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T07 %s\n', ex.message);
end

% ---- T08: session isolation – report files not written to other session -
try
  other_id  = SESSION_ID + 1000;
  other_dir = fullfile('Output', num2str(other_id));
  if ~exist(other_dir, 'dir'); mkdir(other_dir); end

  % Generate report for SESSION_ID; verify nothing appears in other_dir
  ESDC_report(SESSION_ID, 'html');

  other_html = fullfile(other_dir, ['ESDC_report_' num2str(SESSION_ID) '.html']);
  assert_true(~exist(other_html, 'file'), 'T08', ...
    sprintf('report.html appeared in wrong session folder: %s', other_html));

  % Cleanup the temporary directory if it was empty
  d = dir(other_dir);
  if numel(d) == 2  % only . and ..
    rmdir(other_dir);
  end

  pass = pass + 1;
  fprintf('[PASS] T08 session isolation: no files written to other session folder\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T08 %s\n', ex.message);
end

% ---- T09: headline values match XML source ------------------------------
try
  [rdata, ok, ~] = report_data_extract(SESSION_ID);
  assert_true(ok, 'T09', 'data_extract failed');

  % Check that the c_e from rdata matches what is in the XML
  raw = xml2struct(xml_path);
  xml_ce_str = strtrim(raw.best_solutions.case_1.best_1.c_e.Text);
  xml_ce     = str2double(xml_ce_str);
  rdata_ce   = rdata.cases(1).candidates(1).c_e;

  assert_true(abs(xml_ce - rdata_ce) < 1e-3, 'T09', ...
    sprintf('c_e mismatch: XML=%.4f, rdata=%.4f', xml_ce, rdata_ce));
  pass = pass + 1;
  fprintf('[PASS] T09 headline c_e value matches XML source (%.0f m/s)\n', rdata_ce);
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T09 %s\n', ex.message);
end

% ---- T10: HTML contains units and key labels ----------------------------
try
  html_path = fullfile(out_dir, ['ESDC_report_' num2str(SESSION_ID) '.html']);
  if ~exist(html_path, 'file')
    ESDC_report(SESSION_ID, 'html');
  end
  html_text = fileread(html_path);

  required_strings = {'m/s', 'kg', 'Propulsion', 'Mass', 'Session'};
  for k = 1:numel(required_strings)
    assert_true(~isempty(strfind(html_text, required_strings{k})), 'T10', ...
      sprintf('Required string ''%s'' not found in HTML output.', required_strings{k}));
  end
  pass = pass + 1;
  fprintf('[PASS] T10 HTML contains required units and labels\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T10 %s\n', ex.message);
end

% ---- T11: LaTeX contains required section headings ----------------------
try
  tex_path = fullfile(out_dir, ['ESDC_report_' num2str(SESSION_ID) '.tex']);
  if ~exist(tex_path, 'file')
    ESDC_report(SESSION_ID, 'tex');
  end
  tex_text = fileread(tex_path);

  required_sections = {'\section{Run Information}', '\section{Executive Summary}', ...
                       '\section{Inputs', '\section{Methods', ...
                       '\section{System-Level Results}', '\section{Conclusions}'};
  for k = 1:numel(required_sections)
    assert_true(~isempty(strfind(tex_text, required_sections{k})), 'T11', ...
      sprintf('Required section ''%s'' not found in .tex output.', required_sections{k}));
  end
  pass = pass + 1;
  fprintf('[PASS] T11 LaTeX source contains all required section headings\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T11 %s\n', ex.message);
end

% ---- T12: Figures written to session folder ----------------------------
try
  [rdata, ok, ~] = report_data_extract(SESSION_ID);
  assert_true(ok, 'T12', 'data_extract failed');
  fig_info = report_figures(rdata, out_dir);

  assert_true(numel(fig_info) >= 4, 'T12', 'Fewer than 4 figures were generated.');
  for k = 1:numel(fig_info)
    fig_full = fullfile(out_dir, fig_info(k).path);
    assert_true(exist(fig_full, 'file') == 2, 'T12', ...
      sprintf('Figure not found: %s', fig_full));
    info = dir(fig_full);
    assert_true(info.bytes > 1000, 'T12', ...
      sprintf('Figure file too small (%d bytes): %s', info.bytes, fig_full));
  end
  pass = pass + 1;
  fprintf('[PASS] T12 figures written to session folder (%d figure(s))\n', numel(fig_info));
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T12 %s\n', ex.message);
end

% ---- T13: report_compile_pdf returns message when pdflatex absent ------
try
  % Write a trivial .tex file in a temporary location
  tmp_dir = fullfile(out_dir, 'tmp_test_compile');
  if ~exist(tmp_dir, 'dir'); mkdir(tmp_dir); end
  tmp_tex = fullfile(tmp_dir, 'ESDC_report_test.tex');
  fid = fopen(tmp_tex, 'w');
  fprintf(fid, '\\documentclass{article}\\begin{document}Hello.\\end{document}\n');
  fclose(fid);

  [pdf_ok, pdf_msg] = report_compile_pdf(tmp_tex, tmp_dir, 'ESDC_report_test');
  % If pdflatex is present, we accept success or failure; we only verify the
  % function does not throw and returns a char message on failure.
  assert_true(ischar(pdf_msg), 'T13', 'pdf_msg is not a char.');
  if pdf_ok
    fprintf('[PASS] T13 report_compile_pdf: pdflatex found and compilation succeeded\n');
  else
    assert_true(numel(pdf_msg) > 10, 'T13', 'failure message is too short to be actionable.');
    fprintf('[PASS] T13 report_compile_pdf: pdflatex absent/failed with actionable message\n');
  end
  if exist(tmp_dir, 'dir')
    tmp_files = dir(fullfile(tmp_dir,'*'));
    for k = 1:numel(tmp_files)
      if ~tmp_files(k).isdir
        delete(fullfile(tmp_dir, tmp_files(k).name));
      end
    end
    rmdir(tmp_dir);
  end
  pass = pass + 1;
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T13 %s\n', ex.message);
end

% ---- T14: Report generation does not modify XML -------------------------
try
  xml_info_before = dir(xml_path);
  xml_bytes_before = xml_info_before.bytes;

  ESDC_report(SESSION_ID, 'tex');

  xml_info_after  = dir(xml_path);
  xml_bytes_after = xml_info_after.bytes;

  assert_true(xml_bytes_before == xml_bytes_after, 'T14', ...
    sprintf('XML file size changed after report generation: %d -> %d bytes.', ...
            xml_bytes_before, xml_bytes_after));
  pass = pass + 1;
  fprintf('[PASS] T14 generating report does not modify ESDC_best_candidates.xml\n');
catch ex
  fail = fail + 1;
  fprintf('[FAIL] T14 %s\n', ex.message);
end

% ---- Summary -------------------------------------------------------------
fprintf('\n=== test_report summary: %d passed, %d failed, %d skipped ===\n', ...
        pass, fail, skip);
if fail > 0
  error('test_report:failures', '%d test(s) failed.', fail);
end
end


% -----------------------------------------------------------------------
function assert_true(cond, test_id, message)
if ~cond
  error('test_report:%s', sprintf('Assertion failed in %s: %s', test_id, message));
end
end


% -----------------------------------------------------------------------
function setup_paths()
folders = {'Code/Analysis', 'Code/Evolver', 'Code/Input', 'Code/Output', ...
           'Code/Output/Plotting', 'Code/Scaling', 'Code/Support'};
for i = 1:numel(folders)
  if exist(folders{i}, 'dir')
    addpath(folders{i});
  end
end
end
