function report_render_tex(rdata, fig_info, out_dir, gen_time, git_rev, report_base)
% report_render_tex  Write a complete LaTeX source document for an ESDC session report.
%
% PURPOSE:
%   Generates a self-contained .tex file from the structured report data and
%   figure metadata.  All numerical statements and table entries are derived
%   from rdata; no values are hard-coded.  The document follows the required
%   section structure: title/run-info, executive summary, inputs, methods,
%   system-level outputs, subsystem breakdown, component selections,
%   verification, conclusions, and reproducibility appendix.
%
%   NOTE on backslash handling: this function uses fputs (not fprintf) to
%   write LaTeX commands so that Octave does not process escape sequences
%   (e.g. \s, \t, \b) embedded in LaTeX command names.  Numeric values
%   are injected via string concatenation and sprintf.
%
% Parameters:
%   rdata    — struct from report_data_extract
%   fig_info — struct array from report_figures
%   out_dir  — session output directory (e.g. 'Output/1')
%   gen_time — char: report generation timestamp (ISO 8601)
%   git_rev  — char: repository revision string (or 'unavailable')
%
% Output:
%   Writes  <out_dir>/report.tex

if nargin < 4; gen_time     = datestr(now, 'yyyy-mm-ddTHH:MM:SS'); end
if nargin < 5; git_rev      = 'unavailable'; end
if nargin < 6; report_base  = 'ESDC_report'; end

tex_path = fullfile(out_dir, [report_base '.tex']);
fid = fopen(tex_path, 'w');
if fid == -1
  error('report_render_tex:io', 'Cannot open %s for writing.', tex_path);
end

% w(s): write one line using fputs so LaTeX backslash commands are
% preserved verbatim.  Single-quoted Octave strings are literal; they do
% not interpret \n, \t, \b, etc.  Numeric data is inserted via
% string concatenation or sprintf before the call to w().
w = @(s) fputs(fid, [s char(10)]);

%% ========================================================  PREAMBLE
w('\documentclass[11pt,a4paper]{article}');
w('\usepackage[utf8]{inputenc}');
w('\usepackage[T1]{fontenc}');
w('\usepackage{geometry}');
w('\geometry{margin=2.5cm}');
w('\usepackage{amsmath}');
w('\usepackage{booktabs}');
w('\usepackage{longtable}');
w('\usepackage{array}');
w('\usepackage{graphicx}');
w('\usepackage{hyperref}');
w('\usepackage{microtype}');
w('\usepackage{parskip}');
w('\usepackage{caption}');
w('\usepackage{float}');
w('\usepackage{xcolor}');
w('');
w('\hypersetup{colorlinks=true,linkcolor=blue,urlcolor=blue,citecolor=blue}');
w('');
w('\title{Evolutionary Spacecraft Design Code\\[0.5em]');
w(['\large Analysis Session Report --- Session ID~' num2str(rdata.session_id) '}']);
w('\author{ESDC v1.0 (Automated Report Generator)}');
w(['\date{' strrep(gen_time, 'T', ' ') '}']);
w('');
w('\begin{document}');
w('\maketitle');
w('\tableofcontents');
w('\newpage');

%% ========================================================  1. RUN INFORMATION
w('\section{Run Information}');
w('');
w('\begin{tabular}{ll}');
w('  \toprule');
w('  \textbf{Item} & \textbf{Value} \\');
w('  \midrule');
w(['  Session identifier       & ' num2str(rdata.session_id) ' \\']);
w(['  Report generation time   & ' strrep(strrep(gen_time,'T',' '),'_','\_') ' \\']);
w(['  Repository revision      & \texttt{' strrep(git_rev,'_','\_') '} \\']);
w(['  Number of input cases    & ' num2str(rdata.n_cases) ' \\']);
w(['  Result source            & Saved results (\texttt{' ...
   strrep(strrep(rdata.xml_path,'\','/'),'_','\_') '}) \\']);
w('  Report format            & \LaTeX{} / PDF \\');
w('  \bottomrule');
w('\end{tabular}');
w('');
w(['The analysis was performed with the ESDC evolutionary spacecraft design tool. ',...
   'Results are read from the session-specific XML output file; the report does not ',...
   're-execute the model.']);
w('');

%% ========================================================  2. EXECUTIVE SUMMARY
w('\section{Executive Summary}');
w('');

for ci = 1:rdata.n_cases
  miss  = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best  = rdata.cases(ci).candidates(1);

  w(['\subsection*{Input Case ' num2str(ci) '}']);
  w('');

  sc_lbl = strrep(miss.sc_type_label, '_', ' ');
  if isfinite(miss.mass) && isfinite(miss.deltav)
    w(['The analysis objective for input case~' num2str(ci) ' is the preliminary ',...
       'sizing of a ' sc_lbl ' spacecraft with a total wet mass of ',...
       num2str(round(miss.mass)) '~kg and a required velocity increment of ',...
       num2str(round(miss.deltav)) '~m/s.']);
  end

  if isfinite(miss.propulsion_power)
    w(['A propulsion power budget of ' num2str(round(miss.propulsion_power)) '~W ',...
       'and a mission lifetime of ' sprintf('%.1f', miss.mission_duration) '~years ',...
       'are imposed as primary design constraints.']);
  end

  if isfinite(best.c_e) && isfinite(best.thrust)
    w(['The rank-1 candidate employs a ' best.propulsion_system ' thruster burning ',...
       best.propellant ', with an effective exhaust velocity of ',...
       num2str(round(best.c_e)) '~m/s and a thrust of ',...
       sprintf('%.5f', best.thrust) '~N.']);
  end

  m_margin = fnv(best.masses, 'm_margin');
  if isfinite(m_margin)
    w(['The corresponding mass margin is ',...
       sprintf('%.2f', m_margin) '~kg (',...
       sprintf('%.1f', 100 * m_margin / miss.mass) '\% of total wet mass).']);
  end

  w('');
  w(['The system-level mass budget is derived from statistical scaling relationships ',...
     '(scaling mode: ' strrep(miss.scaling_mode_label,'_',' ') '). ',...
     'Subsystem masses are estimated fractions of the post-margin dry mass; ',...
     'propellant mass is computed from the Tsiolkovsky equation applied to the ',...
     'converged exhaust velocity and the required delta-v.']);
  w('');

  if ~isfinite(best.geometry.size_x)
    w(['It has to be noted that geometry estimates (bounding-box dimensions) are ',...
       'not available for this session, as the statistical geometry scaling laws ',...
       'were not populated for this spacecraft class at this run.']);
    w('');
  end
end

%% ========================================================  3. INPUTS
w('\section{Inputs and Boundary Conditions}');
w('');
w(['The following tables list all user-prescribed inputs, distinguished from derived ',...
   'quantities.  Parameters marked ``derived'''' were estimated by the adaptive input ',...
   'pre-processing module from the supplied constraints using SMAD statistical fractions; ',...
   'parameters marked ``prescribed'''' were directly supplied in the input file.']);
w('');

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  w(['\subsection{Input Case ' num2str(ci) '}']);
  w('');
  w('\begin{longtable}{lrrll}');
  w('  \toprule');
  w('  \textbf{Parameter} & \textbf{Value} & \textbf{Unit} & \textbf{Source} & \textbf{Status} \\');
  w('  \midrule');
  w('  \endfirsthead');
  w('  \toprule');
  w('  \textbf{Parameter} & \textbf{Value} & \textbf{Unit} & \textbf{Source} & \textbf{Status} \\');
  w('  \midrule');
  w('  \endhead');
  w('  \bottomrule');
  w('  \endfoot');

  row = @(nm,val,un,src,stat) w(['  ' nm ' & ' val ' & ' un ' & ' src ' & ' stat ' \\']);
  row('Total wet mass ($m_0$)',           fmt_num(miss.mass,'%.0f'),         'kg',  'ESDC\_Input',               'prescribed');
  row('Required delta-v ($\Delta v$)',    fmt_num(miss.deltav,'%.1f'),       'm/s', 'ESDC\_Input',               'prescribed');
  row('Propulsion power',                 fmt_num(miss.propulsion_power,'%.0f'),'W','ESDC\_Input',               'prescribed');
  row('Mission duration',                 fmt_num(miss.mission_duration,'%.1f'),'yr','ESDC\_Input',              'prescribed');
  row('Propulsion time fraction',         fmt_num(miss.propulsion_time_fraction,'%.2f'),'--','SMAD 2011, p.693', 'assumed');
  row('Mass margin fraction',             fmt_num(miss.mass_margin_fraction,'%.2f'),'--','NASA GSFC-STD-1000',   'assumed');
  row('Spacecraft type',                  num2str(miss.sc_type),'--','derived from $\Delta v$',                  'derived');
  row('System scaling mode',              num2str(miss.system_scaling_mode),'--','Simulation\_parameters.yaml', 'prescribed');
  w('\end{longtable}');
  w('');
end

w(['The propulsion time fraction (default 0.10) is drawn from SMAD 2011, p.~693, ',...
   'which reports typical electric propulsion duty cycles of 5--20\% of mission ',...
   'lifetime.  The mass margin fraction of 0.25 follows NASA GSFC-STD-1000.  ',...
   'These defaults may be overridden in the input YAML file.']);
w('');

%% ========================================================  4. METHODS
w('\section{Methods and Assumptions}');
w('');
w('\subsection{Modelling Approach}');
w('');
w(['ESDC applies a steady-state evolutionary algorithm to identify spacecraft designs ',...
   'that maximise the available mass margin subject to the prescribed mission constraints.  ',...
   'Each candidate is characterised by a propulsion technology selection, a propellant type, ',...
   'and continuous propulsion parameters (effective exhaust velocity $c_e$ and thrust $F$).  ',...
   'The system-level mass budget is recomputed for each candidate at every generation; ',...
   'candidates with negative or zero margin are rejected.']);
w('');
w('\subsection{Propellant Mass and the Tsiolkovsky Equation}');
w('');
w(['The propellant mass $m_p$ required to achieve a velocity increment $\Delta v$ from ',...
   'an initial wet mass $m_0$ is computed via the Tsiolkovsky rocket equation:']);
w('\begin{equation}');
w('  m_p = m_0 \left(1 - e^{-\Delta v / c_e}\right)');
w('\end{equation}');
w(['where $c_e$ is the effective exhaust velocity and $m_0$ is the total initial wet mass.  ',...
   'The dry mass is then $m_0 - m_p$.']);
w('');
w('\subsection{Subsystem Mass Budget}');
w('');
w(['Three system scaling modes are available, selectable through ',...
   '\texttt{system\_scaling\_mode}.  Mode~1 applies fixed fractions from SMAD ',...
   'Table~14-18 (Wertz 2011, pp.~422, 424) with a 30\% design margin.  Mode~2 uses ',...
   'polynomial fits to historical spacecraft data (Ehresmann 2021) with the total wet mass ',...
   'as the independent variable.  Mode~3 refines this by using the post-margin dry mass ',...
   'and applies a configurable margin fraction (default 0.25 per NASA GSFC-STD-1000):']);
w('\begin{equation}');
w('  m_\mathrm{dry,eff} = m_\mathrm{dry} \cdot (1 - f_\mathrm{margin})');
w('\end{equation}');
w(['where $f_\mathrm{margin}$ is the mass margin fraction.  ',...
   'Each subsystem mass is then a fraction of $m_\mathrm{dry,eff}$.']);
w('');
w('\subsection{Minimum Thrust Constraint}');
w('');
w(['A minimum thrust requirement is imposed to ensure manoeuvre completion:']);
w('\begin{equation}');
w('  F_\mathrm{min} = \frac{m_p \cdot c_e}{t_\mathrm{burn,max}}');
w('\end{equation}');
w(['where $t_\mathrm{burn,max} = f_\mathrm{prop} \cdot t_\mathrm{mis}$.  ',...
   'Candidates whose thrust falls below $F_\mathrm{min}$ are hard-rejected.']);
w('');
w('\subsection{Evolutionary Optimisation}');
w('');
w(['The evolver implements a steady-state evolutionary strategy in which each lineage ',...
   'evolves independently.  Mutations act on the propulsion technology selection, ',...
   'propellant type, effective exhaust velocity, and thrust.  The objective function ',...
   'is the mass margin $m_\mathrm{margin}$, which is maximised.  A lineage is declared ',...
   'converged when no improvement is observed over a configurable window of generations ',...
   '(\texttt{n\_fails\_to\_converge} in the simulation parameters).']);
w('');
w('\subsection{Component Selection}');
w('');
w(['After evolutionary convergence, each best-per-lineage individual is matched to real ',...
   'hardware from the ESDC reference database.  Thrusters are ranked by proximity to the ',...
   'required thrust (with clustering allowed); tanks by available volume; PPUs by input power.  ',...
   'Component selection is documented in the XML output under ',...
   '\texttt{selected\_thruster}, \texttt{selected\_tank}, and \texttt{selected\_ppu}.']);
w('');
w('\subsection{Evolutionary Optimisation}');
w('');
w(['The evolver implements a steady-state evolutionary strategy in which each lineage ',...
   'evolves independently.  Mutations act on the propulsion technology selection, ',...
   'propellant type, effective exhaust velocity, and thrust.  The objective function ',...
   'is the mass margin $m_\mathrm{margin}$, which is maximised.  A lineage is declared ',...
   'converged when no improvement is observed over a configurable window of generations ',...
   '(\texttt{n\_fails\_to\_converge} in the simulation parameters).']);
w('');
w('\subsection{Component Selection}');
w('');
w(['After evolutionary convergence, each best-per-lineage individual is matched to real ',...
   'hardware from the ESDC reference database.  Thrusters are ranked by proximity to the ',...
   'required thrust (with clustering allowed); tanks by available volume; PPUs by input power.  ',...
   'Component selection is documented in the XML output under ',...
   '\texttt{selected\_thruster}, \texttt{selected\_tank}, and \texttt{selected\_ppu}.']);
w('');
w('\subsection{Scaling Law Output for the Active Session}');
w('');
w(['Figure~\ref{fig:fig_scaling_fractions_case1} illustrates the subsystem mass fractions ',...
   'produced by the active scaling law for the rank-1 candidate of the first input case.  ',...
   'These fractions represent the direct numerical output of the selected scaling mode ',...
   'for this specific design point; they are not derived from a continuous regression curve ',...
   'over a mass range, as the current session contains a single design point.  ',...
   'A multi-point scaling curve would require a parameter sweep across a range of total ',...
   'masses, which is not performed in standard ESDC runs.']);
w('');

for ci = 1:rdata.n_cases
  fig_sf = find_fig(fig_info, ['fig_scaling_fractions_case' num2str(ci)]);
  if isempty(fig_sf); continue; end
  w('\begin{figure}[H]');
  w('  \centering');
  w(['  \includegraphics[width=' fig_sf.width ']{' fig_sf.path '}']);
  w(['  \caption{' fig_sf.caption '}']);
  w(['  \label{fig:' fig_sf.label '}']);
  w('\end{figure}');
  w('');
end

w('\subsection{Model Validity Limits}');
w('');
w('\begin{itemize}');
w(['  \item Subsystem mass fractions are statistical fits; application to spacecraft ',...
   'significantly outside the fitted mass range may yield unreliable fractions.']);
w(['  \item Propellant mass assumes a single combined burn; no multi-impulse trajectory ',...
   'is modelled.']);
w('  \item Structural, thermal, power, and TT\&C masses are statistical estimates only.');
w('  \item Battery sizing, eclipse depth, and power degradation are not modelled.');
w('  \item PPU efficiency is a fixed input parameter.');
w('\end{itemize}');
w('');

%% ========================================================  5. SYSTEM-LEVEL RESULTS
w('\section{System-Level Results}');
w('');

for ci = 1:rdata.n_cases
  miss  = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best  = rdata.cases(ci).candidates(1);
  m     = best.masses;
  pw    = best.powers;

  w(['\subsection{Input Case ' num2str(ci) ' --- Rank-1 Candidate}']);
  w('');

  w('\subsubsection{Propulsion System Summary}');
  w('');
  w('\begin{tabular}{lrl}');
  w('  \toprule');
  w('  \textbf{Parameter} & \textbf{Value} & \textbf{Unit} \\');
  w('  \midrule');
  w(['  Propulsion system   & \texttt{' strrep(best.propulsion_system,'_','\_') '} & -- \\']);
  w(['  Propellant          & ' best.propellant ' & -- \\']);
  w(['  Exhaust velocity $c_e$ & ' num2str(round(best.c_e)) ' & m/s \\']);
  w(['  Thrust $F$          & ' sprintf('%.5f',best.thrust) ' & N \\']);
  w(['  Propulsion power    & ' sprintf('%.1f',best.power_thruster) ' & W \\']);
  w(['  Jet power           & ' sprintf('%.2f',best.power_jet) ' & W \\']);
  w(['  PPU efficiency      & ' sprintf('%.3f',best.eff_PPU) ' & -- \\']);
  w(['  Thruster efficiency & ' sprintf('%.4f',best.eff_thruster) ' & -- \\']);
  w(['  Minimum thrust      & ' sprintf('%.6f',best.thrust_min) ' & N \\']);
  w('  \bottomrule');
  w('\end{tabular}');
  w('');

  w('\subsubsection{System Mass Budget}');
  w('');
  w('\begin{tabular}{lrr}');
  w('  \toprule');
  w('  \textbf{Subsystem} & \textbf{Mass / kg} & \textbf{Fraction / --} \\');
  w('  \midrule');
  total_m = miss.mass;
  mrow = @(lbl,v) w(['  ' lbl ' & ' sprintf('%.2f',v) ...
                     ' & ' sprintf('%.3f',v/max(total_m,1e-9)) ' \\']);
  w(['  Total wet mass       & ' sprintf('%.2f',total_m) ' & 1.000 \\']);
  mrow('Propellant $m_p$',         fnv(m,'mass_propellant'));
  mrow('Dry mass (with margin)',    fnv(m,'m_dry_nomargin'));
  mrow('\quad Mass margin',         fnv(m,'m_margin'));
  mrow('\quad Effective dry',       fnv(m,'m_dry_margin'));
  mrow('Payload',                   fnv(m,'mass_payload'));
  mrow('Structure / mechanisms',    fnv(m,'mass_structmech'));
  mrow('Thermal control',           fnv(m,'mass_thermal'));
  mrow('Power system',              fnv(m,'mass_power'));
  mrow('TT\&C',                     fnv(m,'mass_ttc'));
  mrow('ADCS',                      fnv(m,'mass_adc'));
  mrow('Propulsion',                fnv(m,'mass_propulsion'));
  mrow('Other',                     fnv(m,'mass_other'));
  w('  \bottomrule');
  w('\end{tabular}');
  w('');

  fig_label = ['fig_mass_budget_case' num2str(ci)];
  fi = find_fig(fig_info, fig_label);
  if ~isempty(fi)
    w('\begin{figure}[H]');
    w('  \centering');
    w(['  \includegraphics[width=' fi.width ']{' fi.path '}']);
    w(['  \caption{' fi.caption '}']);
    w(['  \label{fig:' fi.label '}']);
    w('\end{figure}');
    w('');
    w(['As illustrated in Figure~\ref{fig:' fi.label '}, the propellant mass constitutes ',...
       sprintf('%.1f',100*fnv(m,'mass_propellant')/total_m) '\% of the total wet mass, ',...
       'consistent with the low $\Delta v$ achieved by the high-$c_e$ electric propulsion system.  ',...
       'The mass margin (' sprintf('%.2f',fnv(m,'m_margin')) '~kg, ',...
       sprintf('%.1f',100*fnv(m,'m_margin')/total_m) '\% of total mass) represents ',...
       'the primary optimisation objective.']);
    w('');
  end

  w('\subsubsection{System Power Budget}');
  w('');
  w('\begin{tabular}{lrr}');
  w('  \toprule');
  w('  \textbf{Subsystem} & \textbf{Power / W} & \textbf{Fraction / --} \\');
  w('  \midrule');
  total_pw = fnv(pw,'power_total');
  prow = @(lbl,v) w(['  ' lbl ' & ' sprintf('%.2f',v) ...
                     ' & ' sprintf('%.3f',v/max(total_pw,1e-9)) ' \\']);
  w(['  Total bus power     & ' sprintf('%.2f',total_pw) ' & 1.000 \\']);
  prow('Payload',              fnv(pw,'power_payload'));
  prow('Structure / mech.',    fnv(pw,'power_structmech'));
  prow('Thermal',              fnv(pw,'power_thermal'));
  prow('Power system',         fnv(pw,'power_power'));
  prow('TT\&C',                fnv(pw,'power_ttc'));
  prow('ADCS',                 fnv(pw,'power_adc'));
  prow('Propulsion',           fnv(pw,'propulsion_power'));
  w('  \bottomrule');
  w('\end{tabular}');
  w('');

  fi_pw = find_fig(fig_info, ['fig_power_budget_case' num2str(ci)]);
  if ~isempty(fi_pw)
    w('\begin{figure}[H]');
    w('  \centering');
    w(['  \includegraphics[width=' fi_pw.width ']{' fi_pw.path '}']);
    w(['  \caption{' fi_pw.caption '}']);
    w(['  \label{fig:' fi_pw.label '}']);
    w('\end{figure}');
    w('');
  end
end

%% ========================================================  6. SUBSYSTEM RESULTS
w('\section{Subsystem-Level Results}');
w('');
w(['The subsystem masses and powers are statistical estimates from the scaling laws ',...
   'described in Section~3.  The following paragraphs summarise the sizing assumptions ',...
   'and key outputs for each subsystem.']);
w('');

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best = rdata.cases(ci).candidates(1);
  m    = best.masses;

  w(['\subsection{Input Case ' num2str(ci) '}']);
  w('');

  w('\paragraph{Propulsion system.}');
  w(['The propulsion subsystem mass (' sprintf('%.2f',fnv(m,'mass_propulsion')) '~kg) ',...
     'encompasses the thruster, PPU, feed system, and structural mounting, estimated ',...
     'from a technology-specific scaling relationship.  The propellant mass ',...
     '(' sprintf('%.2f',fnv(m,'mass_propellant')) '~kg) is determined from the ',...
     'Tsiolkovsky equation.']);
  w('');

  w('\paragraph{Payload.}');
  w(['The payload mass estimate (' sprintf('%.2f',fnv(m,'mass_payload')) '~kg) is a ',...
     'statistical fraction of the post-margin dry mass; no payload instrument ',...
     'specification is supplied in this input case.']);
  w('');

  w('\paragraph{Structure and mechanisms.}');
  w(['The structural and mechanisms mass (' sprintf('%.2f',fnv(m,'mass_structmech')) '~kg) ',...
     'is estimated by scaling fraction; no structural analysis is performed.']);
  w('');

  w('\paragraph{Power system.}');
  w(['The power system mass (' sprintf('%.2f',fnv(m,'mass_power')) '~kg) accounts for ',...
     'solar arrays, batteries, and power distribution hardware by statistical scaling.  ',...
     'Eclipse depth and degradation margin are not modelled.']);
  w('');

  w('\paragraph{Thermal control.}');
  w(['The thermal control system mass (' sprintf('%.2f',fnv(m,'mass_thermal')) '~kg) ',...
     'is a statistical estimate; no thermal analysis is performed.']);
  w('');

  w('\paragraph{Telemetry, tracking, and command (TT\&C).}');
  w(['The TT\&C mass (' sprintf('%.2f',fnv(m,'mass_ttc')) '~kg) and power ',...
     '(' sprintf('%.2f',fnv(best.powers,'power_ttc')) '~W) are statistical estimates.']);
  w('');

  w('\paragraph{Attitude determination and control system (ADCS).}');
  w(['The ADCS mass (' sprintf('%.2f',fnv(m,'mass_adc')) '~kg) and power ',...
     '(' sprintf('%.2f',fnv(best.powers,'power_adc')) '~W) are statistical estimates; ',...
     'no actuator sizing is performed.']);
  w('');

  w('\paragraph{Mass margin.}');
  w(['A design margin of ' sprintf('%.0f',100*miss.mass_margin_fraction) '\% of the ',...
     'effective dry mass is deducted before subsystem distribution, yielding ',...
     sprintf('%.2f',fnv(m,'m_margin')) '~kg.  This value is the primary objective ',...
     'maximised by the evolutionary search.']);
  w('');
end

%% ========================================================  7. COMPONENT SELECTIONS
w('\section{Component Selections and Rationale}');
w('');
w(['For each best-per-lineage candidate, the component selection module queries the ',...
   'ESDC hardware reference database and identifies the thruster, propellant tank, and ',...
   'PPU that best satisfy the sizing requirements.  Selection is governed by the implemented ',...
   'matching logic: thrusters ranked by proximity to required thrust (with clustering); ',...
   'tanks by available volume; PPUs by input power.']);
w('');

for ci = 1:rdata.n_cases
  if isempty(rdata.cases(ci).candidates); continue; end

  w(['\subsection{Input Case ' num2str(ci) '}']);
  w('');

  n_cand = numel(rdata.cases(ci).candidates);
  w('\subsubsection{Candidate Comparison}');
  w('');
  w('\begin{longtable}{clrrrr}');
  w('  \toprule');
  w('  Rank & Propulsion / Propellant & $c_e$ (m/s) & $F$ (N) & $P$ (W) & Margin (kg) \\');
  w('  \midrule');
  w('  \endfirsthead');
  w('  \toprule');
  w('  Rank & Propulsion / Propellant & $c_e$ (m/s) & $F$ (N) & $P$ (W) & Margin (kg) \\');
  w('  \midrule');
  w('  \endhead');
  w('  \bottomrule');
  w('  \endfoot');
  for ki = 1:n_cand
    cand = rdata.cases(ci).candidates(ki);
    lbl  = [strrep(cand.propulsion_system,'_','\_') ' / ' cand.propellant];
    w(['  ' num2str(ki) ' & \texttt{' lbl '} & ',...
       num2str(round(cand.c_e)) ' & ',...
       sprintf('%.5f',cand.thrust) ' & ',...
       num2str(round(cand.power_thruster)) ' & ',...
       sprintf('%.2f',fnv(cand.masses,'m_margin')) ' \\']);
  end
  w('\end{longtable}');
  w('');

  fig_lbl = ['fig_candidate_comparison_case' num2str(ci)];
  fi = find_fig(fig_info, fig_lbl);
  if ~isempty(fi) && n_cand > 1
    w('\begin{figure}[H]');
    w('  \centering');
    w(['  \includegraphics[width=' fi.width ']{' fi.path '}']);
    w(['  \caption{' fi.caption '}']);
    w(['  \label{fig:' fi.label '}']);
    w('\end{figure}');
    w('');
  end

  best = rdata.cases(ci).candidates(1);
  co   = best.components;

  w('\subsubsection{Selected Hardware --- Rank-1 Candidate}');
  w('');
  w('\begin{tabular}{llll}');
  w('  \toprule');
  w('  \textbf{Component} & \textbf{Name} & \textbf{Manufacturer} & \textbf{Notes} \\');
  w('  \midrule');
  if isfield(co,'thruster_name') && ~isempty(co.thruster_name)
    w(['  Thruster & \texttt{' strrep(co.thruster_name,'_','\_') '} & ',...
       strrep(safe_f(co,'thruster_company'),'_','\_') ' & $\times$',...
       num2str(round(safe_n(co,'n_thrusters'))) ' unit(s) \\']);
  else
    w('  Thruster & (not matched) & -- & -- \\');
  end
  if isfield(co,'tank_name') && ~isempty(co.tank_name)
    w(['  Tank & \texttt{' strrep(co.tank_name,'_','\_') '} & ',...
       strrep(safe_f(co,'tank_company'),'_','\_') ' & $\times$',...
       num2str(round(safe_n(co,'n_tanks'))) ', ',...
       sprintf('%.2f',safe_n(co,'tank_mass_cluster')) '~kg \\']);
  else
    w('  Tank & (not matched) & -- & -- \\');
  end
  if isfield(co,'ppu_name') && ~isempty(co.ppu_name)
    w(['  PPU & \texttt{' strrep(co.ppu_name,'_','\_') '} & ',...
       strrep(safe_f(co,'ppu_company'),'_','\_') ' & ',...
       sprintf('%.1f',safe_n(co,'ppu_power')) '~W, ',...
       sprintf('%.2f',safe_n(co,'ppu_mass')) '~kg \\']);
  else
    w('  PPU & (not matched) & -- & -- \\');
  end
  w('  \bottomrule');
  w('\end{tabular}');
  w('');
  w(['The rank-1 candidate was selected by the evolutionary search as the individual ',...
     'with the highest mass margin among the converged population.  Component matching ',...
     'was performed post-evolution against the ESDC hardware reference database.  ',...
     'When a single thruster does not satisfy the minimum thrust requirement, a cluster ',...
     'of identical units is considered.']);
  w('');
end

%% ========================================================  8. VERIFICATION
w('\section{Verification, Uncertainty, and Limitations}');
w('');
w('\subsection{Mass Budget Closure}');
w('');
for ci = 1:rdata.n_cases
  if isempty(rdata.cases(ci).candidates); continue; end
  miss = rdata.cases(ci).mission;
  best = rdata.cases(ci).candidates(1);
  m    = best.masses;

  m_total   = miss.mass;
  m_prop    = fnv(m,'mass_propellant');
  m_dry     = fnv(m,'m_dry_nomargin');
  m_eff_dry = fnv(m,'m_dry_margin');
  m_sum_sub = fnv(m,'mass_payload') + fnv(m,'mass_structmech') + ...
              fnv(m,'mass_thermal') + fnv(m,'mass_power') + ...
              fnv(m,'mass_ttc') + fnv(m,'mass_adc') + ...
              fnv(m,'mass_propulsion') + fnv(m,'mass_other');
  residual  = m_eff_dry - m_sum_sub;

  w(['\paragraph{Case ' num2str(ci) '.}']);
  w(['Total wet mass: ' sprintf('%.2f',m_total) '~kg = dry mass ',...
     sprintf('%.2f',m_dry) '~kg + propellant ' sprintf('%.2f',m_prop) '~kg.  ',...
     'Effective dry mass after margin deduction: ' sprintf('%.2f',m_eff_dry) '~kg.  ',...
     'Sum of distributed subsystem masses: ' sprintf('%.2f',m_sum_sub) '~kg.  ',...
     'Budget residual: ' sprintf('%.4f',abs(residual)) '~kg (',...
     sprintf('%.2f',100*abs(residual)/max(m_eff_dry,1e-9)) '\% of effective dry mass).']);
  w('');

  if isfield(best.maneuver,'thrust_min_ok')
    if best.maneuver.thrust_min_ok == 1
      w(['The mission time constraint is satisfied by the selected thruster cluster ',...
         '(actual burn time: ' sprintf('%.1f',best.maneuver.duration_actual/1e3) '~ks; ',...
         'minimum thrust: ' sprintf('%.6f',best.thrust_min) '~N).']);
    else
      w('\textbf{Warning:} the mission time constraint is NOT satisfied by the selected hardware.');
    end
  end
  w('');
end

w('\subsection{Uncertainty and Limitations}');
w('');
w(['Subsystem mass and power estimates are derived from statistical scaling laws fitted ',...
   'to historical spacecraft data; associated uncertainties are not quantified in this ',...
   'model version.  The results are first-order estimates suitable for concept-phase ',...
   'trade studies, not for system-level design reviews.']);
w('');
w(['The evolutionary optimisation is stochastic; a fixed random seed (configurable ',...
   'in \texttt{Simulation\_parameters.yaml}) ensures reproducibility.  Changing the seed ',...
   'may alter the rank ordering of candidates with similar margins.']);
w('');

%% ========================================================  9. CONCLUSIONS
w('\section{Conclusions}');
w('');

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best = rdata.cases(ci).candidates(1);
  m    = best.masses;

  tms_str = 'satisfied';
  if isfield(best.maneuver,'thrust_min_ok') && best.maneuver.thrust_min_ok ~= 1
    tms_str = 'NOT satisfied';
  end

  w(['\paragraph{Case ' num2str(ci) '.}']);
  w(['For a ' miss.sc_type_label ' spacecraft with $m_0 = ',...
     num2str(round(miss.mass)) '$~kg and $\Delta v = ',...
     num2str(round(miss.deltav)) '$~m/s, the evolutionary search converged on a ',...
     best.propulsion_system ' / ' best.propellant ' propulsion system ',...
     'with $c_e = ' num2str(round(best.c_e)) '$~m/s and $F = ',...
     sprintf('%.5f',best.thrust) '$~N.  ',...
     'The resulting mass margin of ' sprintf('%.2f',fnv(m,'m_margin')) '~kg ',...
     '(' sprintf('%.1f',100*fnv(m,'m_margin')/miss.mass) '\% of total wet mass) ',...
     'represents the best-among-the-evaluated candidates under the applied mass budget ',...
     'model (mode~' num2str(miss.system_scaling_mode) ', ',...
     sprintf('%.0f',100*miss.mass_margin_fraction) '\% margin fraction).  ',...
     'The mission time constraint is ' tms_str '.']);
  w('');
end

w(['Detailed subsystem design, thermal modelling, power analysis across the eclipse ',...
   'cycle, and propulsion testing are required before these results can be used as ',...
   'budgets for system-level design reviews.']);
w('');

%% ========================================================  APPENDIX
w('\appendix');
w('\section{Reproducibility}');
w('');
w('\subsection{Reproduction Commands}');
w('');
w('\begin{verbatim}');
w('# Run the analysis (from the ESDC repository root):');
w(['octave --eval "ESDC(' num2str(rdata.session_id) '); exit;"']);
w('');
w('# Generate this report (default: PDF):');
w(['esdc_report.bat ' num2str(rdata.session_id)]);
w('');
w('# Generate HTML or LaTeX source:');
w(['esdc_report.bat ' num2str(rdata.session_id) ' html']);
w(['esdc_report.bat ' num2str(rdata.session_id) ' tex']);
w('\end{verbatim}');
w('');

w('\subsection{Input Files}');
w('');
w('\begin{tabular}{ll}');
w('  \toprule');
w('  \textbf{File} & \textbf{Role} \\');
w('  \midrule');
w('  \texttt{Input/ESDC\_Input.yaml} (or .xml) & Mission design constraints \\');
w('  \texttt{Input/ESDC\_Simulation\_parameters.yaml} & Solver and output settings \\');
w('  \texttt{Database/ESDC\_Reference\_Data\_Systems.yaml} & Hardware component database \\');
w('  \texttt{Database/model\_DOF.yaml} & Evolutionary search space definition \\');
w('  \bottomrule');
w('\end{tabular}');
w('');

w('\subsection{Key Implementation Locations}');
w('');
w('\begin{tabular}{ll}');
w('  \toprule');
w('  \textbf{Function} & \textbf{File} \\');
w('  \midrule');
w('  Top-level entry point     & \texttt{ESDC.m} \\');
w('  Mission input processing  & \texttt{Code/Input/input\_processing.m} \\');
w('  Subsystem mass scaling    & \texttt{Code/Scaling/SMAD\_scalings.m} \\');
w('  Evolutionary optimisation & \texttt{Code/Evolver/evolver.m} \\');
w('  Component selection       & \texttt{Code/Analysis/select\_components.m} \\');
w('  XML output generation     & \texttt{Code/Output/output\_XML\_generation.m} \\');
w('  Report generation         & \texttt{Code/Output/ESDC\_report.m} \\');
w('  \bottomrule');
w('\end{tabular}');
w('');
w('\end{document}');

fclose(fid);
fprintf('LaTeX report written to: %s\n', tex_path);
end


% -----------------------------------------------------------------------
function v = fnv(s, field)
if isstruct(s) && isfield(s, field) && isnumeric(s.(field)) && isfinite(s.(field))
  v = s.(field);
else
  v = 0;
end
end

function s = fmt_num(v, fmt)
if isfinite(v); s = sprintf(fmt, v); else; s = 'N/A'; end
end

function v = safe_f(s, field)
if isfield(s, field) && ischar(s.(field)); v = s.(field); else; v = '--'; end
end

function v = safe_n(s, field)
if isfield(s, field) && isnumeric(s.(field)) && isfinite(s.(field))
  v = s.(field);
else
  v = 0;
end
end

function fi = find_fig(fig_info, label)
fi = [];
for k = 1:numel(fig_info)
  if strcmp(fig_info(k).label, label); fi = fig_info(k); return; end
end
end
