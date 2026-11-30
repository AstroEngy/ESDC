function [ok, msg] = report_compile_pdf(tex_path, out_dir, report_base)
% report_compile_pdf  Compile a LaTeX source file to PDF using pdflatex.
%
% PURPOSE:
%   Locates pdflatex on the system PATH, invokes it twice (for cross-references)
%   on tex_path, and places the resulting PDF in out_dir.  Temporary compilation
%   artefacts (.aux, .log, .toc, .out) are removed after a successful compilation.
%   On failure, a descriptive error is returned rather than thrown, allowing the
%   caller to handle it and report an actionable message.
%
% Parameters:
%   tex_path    — full path to the .tex file
%   out_dir     — output directory
%   report_base — base filename without extension (e.g. 'ESDC_report_1')
%
% Parameters:
%   tex_path  — full path to the .tex file (must already exist)
%   out_dir   — output directory; the PDF is written here as report.pdf
%
% Returns:
%   ok   — logical: true when PDF was produced; false otherwise
%   msg  — char: empty on success; actionable description of the failure
%
% Dependencies:
%   pdflatex must be on the system PATH.  MiKTeX, TeX Live, or MacTeX
%   provide this.  On Debian/Ubuntu: sudo apt install texlive-latex-base
%   On Windows: install MiKTeX (https://miktex.org/) and add to PATH.
%   Required LaTeX packages: booktabs, longtable, amsmath, hyperref,
%   microtype, parskip, geometry, caption, float, xcolor.
%
% HOW TO TEST:
%   % Write a trivial .tex file and attempt compilation:
%   fid = fopen('Output/1/test_min.tex','w');
%   fprintf(fid, '\\documentclass{article}\\begin{document}Hello.\\end{document}\n');
%   fclose(fid);
%   [ok,msg] = report_compile_pdf('Output/1/test_min.tex','Output/1');
%   assert(ok, msg);

ok  = false;
msg = '';
if nargin < 3; report_base = 'ESDC_report'; end

% ---- Locate pdflatex ----------------------------------------------------
if ispc()
  [status, pdflatex_path] = system('where pdflatex 2>nul');
else
  [status, pdflatex_path] = system('which pdflatex 2>/dev/null');
end

if status ~= 0 || isempty(strtrim(pdflatex_path))
  msg = ['pdflatex was not found on the system PATH. PDF compilation requires ', ...
         'a LaTeX distribution (MiKTeX on Windows, TeX Live on Linux/macOS). ', ...
         'Install one and ensure pdflatex is on the PATH, then re-run. ', ...
         'Alternatively, compile the LaTeX source manually: ', ...
         'pdflatex -interaction=nonstopmode -output-directory=<out_dir> <tex_path>'];
  return;
end

% ---- Validate tex_path --------------------------------------------------
if ~exist(tex_path, 'file')
  msg = sprintf('LaTeX source not found: %s', tex_path);
  return;
end

% ---- Ensure output directory exists ------------------------------------
if ~exist(out_dir, 'dir')
  [ok_mkdir, mkdir_msg] = mkdir(out_dir);
  if ~ok_mkdir
    msg = sprintf('Cannot create output directory %s: %s', out_dir, mkdir_msg);
    return;
  end
end

% ---- Build pdflatex command (two passes for TOC/cross-references) ------
abs_tex = make_abs_path(tex_path);
abs_out = make_abs_path(out_dir);

% Escape paths for shell
if ispc()
  q = @(p) ['"' p '"'];
else
  q = @(p) strrep(p, ' ', '\ ');
end

cmd = sprintf('pdflatex -interaction=nonstopmode -output-directory=%s %s', ...
              q(abs_out), q(abs_tex));

% ---- First pass ---------------------------------------------------------
[st1, out1] = system(cmd);
if st1 ~= 0
  msg = sprintf(['pdflatex first pass failed (exit %d).\n', ...
                 'Command: %s\n', ...
                 'Output (last 30 lines):\n%s'], ...
                st1, cmd, last_n_lines(out1, 30));
  return;
end

% ---- Second pass (resolves TOC and cross-references) -------------------
[st2, out2] = system(cmd);
if st2 ~= 0
  msg = sprintf(['pdflatex second pass failed (exit %d).\n', ...
                 'Output (last 30 lines):\n%s'], st2, last_n_lines(out2, 30));
  return;
end

% ---- Check PDF was produced --------------------------------------------
pdf_path = fullfile(abs_out, [report_base '.pdf']);
if ~exist(pdf_path, 'file')
  msg = sprintf('pdflatex returned success but %s not found in %s.', [report_base '.pdf'], abs_out);
  return;
end

% ---- Remove compilation artefacts -------------------------------------
artefacts = {'.aux', '.log', '.toc', '.out'};
for k = 1:numel(artefacts)
  art = fullfile(abs_out, [report_base artefacts{k}]);
  if exist(art, 'file'); delete(art); end
end

ok  = true;
fprintf('PDF report written to: %s\n', pdf_path);
end


% -----------------------------------------------------------------------
function p = make_abs_path(p)
% Return absolute path; leave alone if already absolute.
if ~ispc() && p(1) == '/'
  return;
end
if ispc() && numel(p) >= 2 && p(2) == ':'
  return;
end
p = fullfile(pwd(), p);
end


% -----------------------------------------------------------------------
function s = last_n_lines(text, n)
lines = strsplit(text, '\n');
start = max(1, numel(lines) - n + 1);
s = strjoin(lines(start:end), '\n');
end
