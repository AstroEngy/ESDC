% ESDC_report — Generate a technical report for an ESDC analysis session.
%
% PURPOSE:
%   Produces a report (PDF, HTML, or LaTeX source) from the saved results
%   of an ESDC session.  The session is identified by runID, which must
%   correspond to an existing Output/<runID>/ directory containing the file
%   ESDC_best_candidates.xml.  The report is written to Output/<runID>/.
%
%   This function does NOT re-run the model; it reads previously saved results.
%
% USAGE (called from Octave):
%   ESDC_report(runID)                    % format from Simulation_parameters, else PDF
%   ESDC_report(runID, 'pdf')             % explicit PDF (requires pdflatex)
%   ESDC_report(runID, 'html')            % self-contained HTML
%   ESDC_report(runID, 'tex')             % LaTeX source only
%   ESDC_report(runID, 'pdf', config)     % pass existing config struct (from ESDC run)
%
% COMMAND-LINE USAGE (via wrapper script):
%   esdc_report.bat <runID>               % Windows, format from config or default PDF
%   esdc_report.bat <runID> [format]      % Windows, explicit format
%   ./esdc_report.sh  <runID>             % Linux/macOS
%   ./esdc_report.sh  <runID> [format]
%
% Parameters:
%   runID      (integer): Session identifier.
%   format_str (char, optional): 'pdf' (default), 'html', 'tex', or 'none'.
%              When omitted, reads Simulation_parameters.output.report.format
%              from the config file; falls back to 'pdf'.
%   config     (struct, optional): Already-loaded simulation parameters struct.
%              When supplied, format_str must also be supplied.
%
% Output filename:
%   ESDC_report_<runID>.pdf  /  ESDC_report_<runID>.html  /  ESDC_report_<runID>.tex
%   All written to Output/<runID>/.
%
% Dependencies:
%   PDF format: pdflatex on system PATH (MiKTeX or TeX Live).
%   HTML / TeX: only GNU Octave, no additional dependencies.

function ESDC_report(runID, format_str, config)

% ---- Add required code paths (safe to call repeatedly) -----------------
repo_folders = {'Code/Analysis', 'Code/Evolver', 'Code/Input', 'Code/Output', ...
                'Code/Output/Plotting', 'Code/Scaling', 'Code/Support'};
for i = 1:numel(repo_folders)
  if exist(repo_folders{i}, 'dir'); addpath(repo_folders{i}); end
end

% ---- Validate session ID -----------------------------------------------
if ~isnumeric(runID) || ~isscalar(runID) || runID ~= floor(runID) || runID < 0
  error('ESDC_report:bad_session_id', ...
    'runID must be a non-negative integer; received: %s', mat2str(runID));
end

out_dir  = fullfile('Output', num2str(runID));
xml_path = fullfile(out_dir, 'ESDC_best_candidates.xml');

if ~exist(out_dir, 'dir')
  error('ESDC_report:no_session', ...
    'Session directory not found: %s\nRun ESDC(%d) first.', out_dir, runID);
end
if ~exist(xml_path, 'file')
  error('ESDC_report:no_results', ...
    ['Results file not found: %s\n', ...
     'Ensure Simulation_parameters.output.xml.optimal_candidates > 0 and re-run ESDC(%d).'], ...
    xml_path, runID);
end

% ---- Resolve format ----------------------------------------------------
if nargin >= 3 && isstruct(config)
  % config passed from ESDC.m — read format from it
  cfg_format = config_report_format(config);
else
  cfg_format = '';
end

if nargin >= 2 && ~isempty(format_str)
  % explicit CLI / caller override always wins
  format_str = lower(strtrim(format_str));
elseif ~isempty(cfg_format)
  format_str = cfg_format;
else
  % last resort: try reading config from disk
  try
    cfg = read_input_simulation_parameter();
    format_str = config_report_format(cfg);
  catch
    format_str = 'pdf';
  end
  if isempty(format_str); format_str = 'pdf'; end
end

valid_formats = {'pdf', 'html', 'tex', 'none'};
if ~any(strcmp(format_str, valid_formats))
  error('ESDC_report:bad_format', ...
    'Unsupported format ''%s''. Valid options: pdf, html, tex, none.', format_str);
end

if strcmp(format_str, 'none')
  fprintf('ESDC_report: report generation skipped (format=none).\n');
  return;
end

% ---- Canonical report base name ----------------------------------------
report_base = ['ESDC_report_' num2str(runID)];

% ---- Obtain repository version identifier (git) ------------------------
git_rev  = get_git_rev();
gen_time = datestr(now, 'yyyy-mm-ddTHH:MM:SS');

fprintf('ESDC_report: loading session %d from %s\n', runID, xml_path);

% ---- 1. Load and validate session data ---------------------------------
[rdata, ok, msg] = report_data_extract(runID);
if ~ok
  error('ESDC_report:data_extract', 'Session %d load failed: %s', runID, msg);
end
fprintf('ESDC_report: %d input case(s) loaded.\n', rdata.n_cases);

% ---- 2. Generate figures -----------------------------------------------
fprintf('ESDC_report: generating figures...\n');
fig_info = report_figures(rdata, out_dir);
fprintf('ESDC_report: %d figure(s) generated.\n', numel(fig_info));

% ---- 3. Render and (for pdf) compile -----------------------------------
switch format_str

  case 'tex'
    fprintf('ESDC_report: rendering LaTeX source...\n');
    report_render_tex(rdata, fig_info, out_dir, gen_time, git_rev, report_base);
    out_path = fullfile(out_dir, [report_base '.tex']);
    fprintf('Report written to: %s\n', out_path);
    fprintf('To compile:  pdflatex -output-directory %s %s\n', out_dir, out_path);

  case 'html'
    fprintf('ESDC_report: rendering HTML...\n');
    report_render_html(rdata, fig_info, out_dir, gen_time, git_rev, report_base);
    fprintf('Report written to: %s\n', fullfile(out_dir, [report_base '.html']));

  case 'pdf'
    fprintf('ESDC_report: rendering LaTeX...\n');
    report_render_tex(rdata, fig_info, out_dir, gen_time, git_rev, report_base);
    tex_path = fullfile(out_dir, [report_base '.tex']);

    fprintf('ESDC_report: compiling PDF...\n');
    [pdf_ok, pdf_msg] = report_compile_pdf(tex_path, out_dir, report_base);
    if ~pdf_ok
      error('ESDC_report:pdf_compile', ...
        ['PDF compilation failed. %s\n',...
         'LaTeX source: %s\nInstall pdflatex and retry, or use --format tex.'], ...
        pdf_msg, tex_path);
    end
    fprintf('Report written to: %s\n', fullfile(out_dir, [report_base '.pdf']));
end

fprintf('ESDC_report: session %d report complete.\n', runID);
end


% -----------------------------------------------------------------------
function fmt = config_report_format(cfg)
fmt = '';
try
  fmt = lower(strtrim(cfg.Simulation_parameters.output.report.format));
catch
end
end


% -----------------------------------------------------------------------
function rev = get_git_rev()
if ispc()
  [st, out] = system('git rev-parse --short HEAD 2>nul');
else
  [st, out] = system('git rev-parse --short HEAD 2>/dev/null');
end
if st == 0 && ~isempty(strtrim(out))
  rev = strtrim(out);
else
  rev = 'unavailable';
end
end
