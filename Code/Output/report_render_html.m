function report_render_html(rdata, fig_info, out_dir, gen_time, git_rev, report_base)
% report_render_html  Write a self-contained HTML report for an ESDC session.
%
% PURPOSE:
%   Generates a portable HTML document that is equivalent in content to the
%   LaTeX output produced by report_render_tex.  Figures are referenced with
%   relative paths so the HTML file remains portable alongside its supporting
%   assets within the session output folder.  No external CSS frameworks or
%   network dependencies are used.
%
% Parameters:
%   rdata    — struct from report_data_extract
%   fig_info — struct array from report_figures
%   out_dir  — session output directory (e.g. 'Output/1')
%   gen_time — char: generation timestamp (ISO 8601)
%   git_rev  — char: repository revision (or 'unavailable')
%
% Output:
%   Writes <out_dir>/report.html

if nargin < 4; gen_time    = datestr(now, 'yyyy-mm-ddTHH:MM:SS'); end
if nargin < 5; git_rev     = 'unavailable'; end
if nargin < 6; report_base = 'ESDC_report'; end

html_path = fullfile(out_dir, [report_base '.html']);
fid = fopen(html_path, 'w');
if fid == -1
  error('report_render_html:io', 'Cannot open %s for writing.', html_path);
end

p  = @(fmt, varargin) fprintf(fid, [fmt '\n'], varargin{:});
ph = @(s) fprintf(fid, '%s\n', s);

%% ==============================================================  HTML HEADER
ph('<!DOCTYPE html>');
ph('<html lang="en">');
ph('<head>');
ph('<meta charset="UTF-8">');
ph('<meta name="viewport" content="width=device-width, initial-scale=1.0">');
p('<title>ESDC Session Report -- Session %d</title>', rdata.session_id);
ph('<style>');
ph('  body { font-family: "Georgia", serif; font-size: 11pt; max-width: 900px; margin: 2cm auto; line-height: 1.6; color: #222; }');
ph('  h1 { font-size: 1.6em; border-bottom: 2px solid #333; padding-bottom: 0.3em; }');
ph('  h2 { font-size: 1.3em; margin-top: 2em; border-bottom: 1px solid #ccc; }');
ph('  h3 { font-size: 1.1em; margin-top: 1.5em; }');
ph('  h4 { font-size: 1.0em; font-style: italic; }');
ph('  table { border-collapse: collapse; width: 100%; margin: 1em 0; font-size: 10pt; }');
ph('  th, td { border: 1px solid #bbb; padding: 0.4em 0.7em; text-align: left; }');
ph('  th { background-color: #f0f0f0; font-weight: bold; }');
ph('  tr:nth-child(even) { background-color: #fafafa; }');
ph('  figure { margin: 1.5em 0; text-align: center; }');
ph('  figcaption { font-size: 9pt; color: #555; margin-top: 0.4em; font-style: italic; }');
ph('  img { max-width: 90%; border: 1px solid #ddd; }');
ph('  pre, code { background: #f5f5f5; padding: 0.2em 0.4em; font-size: 9pt; border-radius: 3px; }');
ph('  pre { padding: 1em; overflow-x: auto; }');
ph('  .warning { color: #b00; font-weight: bold; }');
ph('  .toc { background: #f8f8f8; padding: 1em; border-left: 4px solid #888; margin-bottom: 2em; }');
ph('  .toc a { display: block; text-decoration: none; color: #334; margin: 0.2em 0; }');
ph('  .toc a:hover { text-decoration: underline; }');
ph('  math { font-style: italic; }');
ph('</style>');
ph('</head>');
ph('<body>');

%% ==============================================================  TITLE
p('<h1>Evolutionary Spacecraft Design Code<br>Analysis Session Report &mdash; Session&nbsp;%d</h1>', rdata.session_id);
p('<p><em>Generated: %s</em></p>', strrep(gen_time,'T',' '));
ph('');

%% ==============================================================  TOC
ph('<div class="toc">');
ph('<strong>Contents</strong>');
ph('<a href="#run-info">1. Run Information</a>');
ph('<a href="#summary">2. Executive Summary</a>');
ph('<a href="#inputs">3. Inputs and Boundary Conditions</a>');
ph('<a href="#methods">4. Methods and Assumptions</a>');
ph('<a href="#system">5. System-Level Results</a>');
ph('<a href="#subsystem">6. Subsystem-Level Results</a>');
ph('<a href="#components">7. Component Selections</a>');
ph('<a href="#verification">8. Verification, Uncertainty, and Limitations</a>');
ph('<a href="#conclusions">9. Conclusions</a>');
ph('<a href="#reproducibility">A. Reproducibility</a>');
ph('</div>');

%% ==============================================================  1. RUN INFO
ph('<h2 id="run-info">1. Run Information</h2>');
ph('<table>');
ph('<tr><th>Item</th><th>Value</th></tr>');
p('<tr><td>Session identifier</td><td>%d</td></tr>', rdata.session_id);
p('<tr><td>Report generation time</td><td>%s</td></tr>', strrep(gen_time,'T',' '));
p('<tr><td>Repository revision</td><td><code>%s</code></td></tr>', git_rev);
p('<tr><td>Number of input cases</td><td>%d</td></tr>', rdata.n_cases);
p('<tr><td>Result source</td><td><code>%s</code></td></tr>', strrep(rdata.xml_path,'\','/'));
ph('<tr><td>Report format</td><td>HTML</td></tr>');
ph('</table>');
p('<p>The analysis was performed with the ESDC evolutionary spacecraft design tool. Results are read from the session-specific XML output file; the report does not re-execute the model.</p>');

%% ==============================================================  2. EXECUTIVE SUMMARY
ph('<h2 id="summary">2. Executive Summary</h2>');

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best = rdata.cases(ci).candidates(1);
  m    = best.masses;

  p('<h3>Input Case %d</h3>', ci);

  if isfinite(miss.mass) && isfinite(miss.deltav)
    p(['<p>The analysis objective for input case&nbsp;%d is the preliminary sizing of a ',...
       '%s spacecraft with a total wet mass of %.0f&nbsp;kg and a required velocity increment ',...
       'of %.0f&nbsp;m/s.'], ci, miss.sc_type_label, miss.mass, miss.deltav);
  end
  if isfinite(miss.propulsion_power)
    p(['A propulsion power budget of %.0f&nbsp;W and a mission lifetime of %.1f&nbsp;years ',...
       'are imposed as primary design constraints.</p>'], miss.propulsion_power, miss.mission_duration);
  end

  if isfinite(best.c_e) && isfinite(best.thrust)
    p(['<p>The rank-1 candidate employs a %s thruster burning %s, with an effective exhaust ',...
       'velocity of %.0f&nbsp;m/s and a thrust of %.5f&nbsp;N.</p>'], ...
      best.propulsion_system, best.propellant, best.c_e, best.thrust);
  end
  if isfinite(fnv(m,'m_margin'))
    p('<p>The corresponding mass margin is %.2f&nbsp;kg (%.1f&nbsp;%% of total wet mass).</p>', ...
      fnv(m,'m_margin'), 100*fnv(m,'m_margin')/miss.mass);
  end
  p(['<p>The system-level mass budget is derived from statistical scaling relationships ',...
     '(scaling mode: %s). Subsystem masses are estimated fractions of the post-margin ',...
     'dry mass; propellant mass is computed from the Tsiolkovsky equation.</p>'], ...
    miss.scaling_mode_label);
end

%% ==============================================================  3. INPUTS
ph('<h2 id="inputs">3. Inputs and Boundary Conditions</h2>');
p(['<p>The following tables list all user-prescribed inputs. Parameters marked ',...
   '<em>derived</em> were estimated from supplied constraints using SMAD statistical ',...
   'fractions; parameters marked <em>prescribed</em> were directly supplied in the ',...
   'input file.</p>']);

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  p('<h3>Input Case %d</h3>', ci);
  ph('<table>');
  ph('<tr><th>Parameter</th><th>Value</th><th>Unit</th><th>Source</th><th>Status</th></tr>');
  row_h = @(name,val,unit,src,stat) ...
    fprintf(fid, '<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>\n', name, val, unit, src, stat);
  row_h('Total wet mass (m<sub>0</sub>)', fmt_num(miss.mass,'%.0f'), 'kg', 'ESDC_Input', 'prescribed');
  row_h('Required &Delta;v',              fmt_num(miss.deltav,'%.1f'), 'm/s', 'ESDC_Input', 'prescribed');
  row_h('Propulsion power (P<sub>prop</sub>)', fmt_num(miss.propulsion_power,'%.0f'), 'W', 'ESDC_Input', 'prescribed');
  row_h('Mission duration (t<sub>mis</sub>)',  fmt_num(miss.mission_duration,'%.1f'), 'yr', 'ESDC_Input', 'prescribed');
  row_h('Propulsion time fraction', fmt_num(miss.propulsion_time_fraction,'%.2f'), '--', 'SMAD 2011, p.693', 'assumed');
  row_h('Mass margin fraction',     fmt_num(miss.mass_margin_fraction,'%.2f'),     '--', 'NASA GSFC-STD-1000', 'assumed');
  row_h('Spacecraft type',          num2str(miss.sc_type), '--', 'derived from &Delta;v', 'derived');
  row_h('System scaling mode',      num2str(miss.system_scaling_mode), '--', 'Simulation_parameters.yaml', 'prescribed');
  ph('</table>');
end

%% ==============================================================  4. METHODS
ph('<h2 id="methods">4. Methods and Assumptions</h2>');
ph('<h3>4.1 Modelling Approach</h3>');
p(['<p>ESDC applies a steady-state evolutionary algorithm to identify spacecraft designs ',...
   'that maximise the available mass margin subject to the prescribed mission constraints. ',...
   'Each candidate is characterised by a propulsion technology selection, a propellant type, ',...
   'and continuous propulsion parameters (effective exhaust velocity <em>c<sub>e</sub></em> ',...
   'and thrust <em>F</em>). The system-level mass budget is recomputed for each candidate ',...
   'at every generation; candidates with negative or zero margin are rejected.</p>']);

ph('<h3>4.2 Propellant Mass (Tsiolkovsky Equation)</h3>');
p(['<p>The propellant mass <em>m<sub>p</sub></em> required to achieve &Delta;v from initial ',...
   'wet mass <em>m</em><sub>0</sub> is:</p>']);
p('<blockquote><em>m<sub>p</sub> = m<sub>0</sub> &middot; (1 &minus; e<sup>&minus;&Delta;v/c<sub>e</sub></sup>)</em></blockquote>');
p(['<p>where <em>c<sub>e</sub></em> is the effective exhaust velocity. ',...
   'The dry mass is then <em>m</em><sub>0</sub> &minus; <em>m<sub>p</sub></em>.</p>']);

ph('<h3>4.3 Subsystem Mass Budget</h3>');
p(['<p>Three system scaling modes are available. Mode&nbsp;1 applies fixed fractions from ',...
   'SMAD Table&nbsp;14-18 (Wertz 2011, pp.&nbsp;422, 424) with a 30%% design margin. ',...
   'Mode&nbsp;2 uses polynomial fits to historical spacecraft data (Ehresmann 2021) ',...
   'with the total wet mass as the independent variable. ',...
   'Mode&nbsp;3 refines this by using the post-margin dry mass and applies a configurable ',...
   'margin fraction (default 0.25 per NASA GSFC-STD-1000).</p>']);

ph('<h3>4.4 Minimum Thrust Constraint</h3>');
p(['<p>A minimum thrust requirement is imposed to ensure manoeuvre completion within ',...
   'the allocated burn time:</p>']);
p('<blockquote><em>F<sub>min</sub> = m<sub>p</sub> &middot; c<sub>e</sub> / t<sub>burn,max</sub></em></blockquote>');
p(['<p>where <em>t<sub>burn,max</sub> = f<sub>prop</sub> &middot; t<sub>mis</sub></em>. ',...
   'Candidates with thrust below <em>F<sub>min</sub></em> are hard-rejected.</p>']);

ph('<h3>4.5 Evolutionary Optimisation</h3>');
p(['<p>The evolver implements a steady-state evolutionary strategy in which each lineage ',...
   'evolves independently. Mutations act on the propulsion technology selection, propellant ',...
   'type, effective exhaust velocity, and thrust. The objective function is the mass margin ',...
   '<em>m<sub>margin</sub></em>, which is maximised. A lineage is declared converged when ',...
   'no improvement is observed over a configurable window of generations ',...
   '(<code>n_fails_to_converge</code> in the simulation parameters).</p>']);

ph('<h3>4.6 Component Selection</h3>');
p(['<p>After evolutionary convergence, each best-per-lineage individual is matched to real ',...
   'hardware from the ESDC reference database. Thrusters are ranked by proximity to the ',...
   'required thrust (with clustering allowed); tanks by available volume; PPUs by input power. ',...
   'Component selection is documented in the XML output under ',...
   '<code>selected_thruster</code>, <code>selected_tank</code>, and ',...
   '<code>selected_ppu</code>.</p>']);

ph('<h3>4.7 Scaling Law Output for the Active Session</h3>');
p(['<p>The figure below illustrates the subsystem mass fractions produced by the active ',...
   'scaling law for the rank-1 candidate of each input case. These fractions represent ',...
   'the direct numerical output of the selected scaling mode for this design point; ',...
   'a continuous regression curve over a mass range would require a parameter sweep, ',...
   'which is not performed in standard ESDC runs.</p>']);

for ci = 1:rdata.n_cases
  fi_sf = find_fig(fig_info, sprintf('fig_scaling_fractions_case%d', ci));
  if ~isempty(fi_sf)
    ph('<figure>');
    fprintf(fid, '<img src="%s" alt="Scaling law fractions, case %d">\n', fi_sf.path, ci);
    fprintf(fid, '<figcaption><strong>Figure.</strong> %s</figcaption>\n', fi_sf.caption);
    ph('</figure>');
  end
end

ph('<h3>4.8 Model Validity Limits</h3>');
ph('<ul>');
ph('  <li>Subsystem mass fractions from statistical fits; applicable mass range follows the ESDC reference database coverage.</li>');
ph('  <li>Propellant mass assumes a single combined burn; no multi-impulse trajectory is modelled.</li>');
ph('  <li>Structural, thermal, power, and TT&amp;C masses are statistical estimates; no physics-based analysis is performed.</li>');
ph('  <li>Battery sizing, eclipse depth, and power degradation are not modelled.</li>');
ph('  <li>PPU efficiency is treated as a fixed input parameter.</li>');
ph('</ul>');

%% ==============================================================  5. SYSTEM-LEVEL RESULTS
ph('<h2 id="system">5. System-Level Results</h2>');

for ci = 1:rdata.n_cases
  miss  = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best  = rdata.cases(ci).candidates(1);
  m     = best.masses;
  pw    = best.powers;

  p('<h3>Input Case %d &mdash; Rank-1 Candidate</h3>', ci);
  ph('<h4>Propulsion System Summary</h4>');
  ph('<table>');
  ph('<tr><th>Parameter</th><th>Value</th><th>Unit</th></tr>');
  rw = @(n,v,u) fprintf(fid,'<tr><td>%s</td><td>%s</td><td>%s</td></tr>\n',n,v,u);
  rw('Propulsion system type', best.propulsion_system, '--');
  rw('Propellant', best.propellant, '--');
  rw('Effective exhaust velocity c<sub>e</sub>', fmt_num(best.c_e,'%.0f'), 'm/s');
  rw('Thrust F', fmt_num(best.thrust,'%.5f'), 'N');
  rw('Propulsion input power', fmt_num(best.power_thruster,'%.1f'), 'W');
  rw('Jet power', fmt_num(best.power_jet,'%.2f'), 'W');
  rw('PPU efficiency &eta;<sub>PPU</sub>', fmt_num(best.eff_PPU,'%.3f'), '--');
  rw('Thruster efficiency &eta;<sub>t</sub>', fmt_num(best.eff_thruster,'%.4f'), '--');
  rw('Minimum required thrust', fmt_num(best.thrust_min,'%.6f'), 'N');
  ph('</table>');

  ph('<h4>Mass Budget</h4>');
  ph('<table>');
  ph('<tr><th>Subsystem</th><th>Mass&nbsp;/&nbsp;kg</th><th>Fraction</th></tr>');
  total_m = miss.mass;
  pct = @(v) sprintf('%.3f', v / max(total_m, 1e-9));
  rw2 = @(n,v) fprintf(fid,'<tr><td>%s</td><td>%.2f</td><td>%s</td></tr>\n',n,v,pct(v));
  rw2('Total wet mass', total_m);
  rw2('Propellant m_p', fnv(m,'mass_propellant'));
  rw2('Dry mass (with margin)', fnv(m,'m_dry_nomargin'));
  rw2('&nbsp;&nbsp;Mass margin', fnv(m,'m_margin'));
  rw2('&nbsp;&nbsp;Effective dry', fnv(m,'m_dry_margin'));
  rw2('Payload', fnv(m,'mass_payload'));
  rw2('Structure / mechanisms', fnv(m,'mass_structmech'));
  rw2('Thermal control', fnv(m,'mass_thermal'));
  rw2('Power system', fnv(m,'mass_power'));
  rw2('TT&amp;C', fnv(m,'mass_ttc'));
  rw2('ADCS', fnv(m,'mass_adc'));
  rw2('Propulsion', fnv(m,'mass_propulsion'));
  rw2('Other', fnv(m,'mass_other'));
  ph('</table>');

  % Mass budget figure
  fi = find_fig(fig_info, sprintf('fig_mass_budget_case%d', ci));
  if ~isempty(fi)
    ph('<figure>');
    p('<img src="%s" alt="Mass budget bar chart, case %d">', fi.path, ci);
    p('<figcaption><strong>Figure.</strong> %s</figcaption>', fi.caption);
    ph('</figure>');
    p(['<p>As illustrated in the figure above, the propellant mass constitutes ',...
       '%.1f&nbsp;%% of the total wet mass. ',...
       'The mass margin (%.2f&nbsp;kg, %.1f&nbsp;%%) is the primary quantity maximised by ',...
       'the evolutionary algorithm.</p>'], ...
      100*fnv(m,'mass_propellant')/total_m, ...
      fnv(m,'m_margin'), 100*fnv(m,'m_margin')/total_m);
  end

  ph('<h4>Power Budget</h4>');
  ph('<table>');
  ph('<tr><th>Subsystem</th><th>Power&nbsp;/&nbsp;W</th><th>Fraction</th></tr>');
  total_pw = fnv(pw,'power_total');
  pct_pw = @(v) sprintf('%.3f', v / max(total_pw, 1e-9));
  rw3 = @(n,v) fprintf(fid,'<tr><td>%s</td><td>%.2f</td><td>%s</td></tr>\n',n,v,pct_pw(v));
  rw3('Total bus power', total_pw);
  rw3('Payload', fnv(pw,'power_payload'));
  rw3('Structure / mechanisms', fnv(pw,'power_structmech'));
  rw3('Thermal control', fnv(pw,'power_thermal'));
  rw3('Power system', fnv(pw,'power_power'));
  rw3('TT&amp;C', fnv(pw,'power_ttc'));
  rw3('ADCS', fnv(pw,'power_adc'));
  rw3('Propulsion', fnv(pw,'propulsion_power'));
  ph('</table>');

  fi_pw = find_fig(fig_info, sprintf('fig_power_budget_case%d', ci));
  if ~isempty(fi_pw)
    ph('<figure>');
    p('<img src="%s" alt="Power budget bar chart, case %d">', fi_pw.path, ci);
    p('<figcaption><strong>Figure.</strong> %s</figcaption>', fi_pw.caption);
    ph('</figure>');
  end
end

%% ==============================================================  6. SUBSYSTEM
ph('<h2 id="subsystem">6. Subsystem-Level Results</h2>');
p(['<p>Subsystem masses and powers are statistical estimates from the scaling ',...
   'laws described in Section&nbsp;4. The following paragraphs summarise the ',...
   'sizing assumptions for each subsystem.</p>']);

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best = rdata.cases(ci).candidates(1);
  m    = best.masses;

  p('<h3>Input Case %d</h3>', ci);
  p(['<p><strong>Propulsion system.</strong> The propulsion subsystem mass ',...
     '(%.2f&nbsp;kg) encompasses the thruster, PPU, feed system, and structural ',...
     'mounting, estimated from a technology-specific scaling relationship. ',...
     'The propellant mass (%.2f&nbsp;kg) is determined from the Tsiolkovsky equation.</p>'], ...
    fnv(m,'mass_propulsion'), fnv(m,'mass_propellant'));
  p(['<p><strong>Payload.</strong> The payload mass estimate (%.2f&nbsp;kg) is a ',...
     'statistical fraction of the post-margin dry mass; no payload instrument ',...
     'specification is supplied in this input case.</p>'], fnv(m,'mass_payload'));
  p(['<p><strong>Structure and mechanisms.</strong> The structural and mechanisms ',...
     'mass (%.2f&nbsp;kg) is estimated from the total dry mass by scaling fraction; ',...
     'no structural analysis is performed.</p>'], fnv(m,'mass_structmech'));
  p(['<p><strong>Power system.</strong> The power system mass (%.2f&nbsp;kg) ',...
     'accounts for solar arrays, batteries, and power distribution hardware ',...
     'estimated by statistical scaling. Eclipse depth and degradation margin ',...
     'are not modelled.</p>'], fnv(m,'mass_power'));
  p(['<p><strong>Thermal control.</strong> The thermal control system mass ',...
     '(%.2f&nbsp;kg) is a statistical estimate; no thermal analysis is performed.</p>'], ...
    fnv(m,'mass_thermal'));
  p(['<p><strong>TT&amp;C.</strong> The TT&amp;C mass (%.2f&nbsp;kg) and power ',...
     '(%.2f&nbsp;W) are statistical estimates from the reference database.</p>'], ...
    fnv(m,'mass_ttc'), fnv(best.powers,'power_ttc'));
  p(['<p><strong>ADCS.</strong> The ADCS mass (%.2f&nbsp;kg) and power ',...
     '(%.2f&nbsp;W) are statistical estimates; no actuator sizing is performed.</p>'], ...
    fnv(m,'mass_adc'), fnv(best.powers,'power_adc'));
  p(['<p><strong>Mass margin.</strong> A design margin of %.0f&nbsp;%% of the ',...
     'effective dry mass is deducted before subsystem distribution, yielding ',...
     'an absolute margin of %.2f&nbsp;kg. This value is the primary objective ',...
     'maximised by the evolutionary search.</p>'], ...
    100*miss.mass_margin_fraction, fnv(m,'m_margin'));
end

%% ==============================================================  7. COMPONENT SELECTIONS
ph('<h2 id="components">7. Component Selections and Rationale</h2>');
p(['<p>Component selection queries the ESDC hardware reference database ',...
   'post-evolution. Thrusters are ranked by proximity to the required thrust ',...
   '(with clustering allowed); tanks by available volume; PPUs by input power. ',...
   'No global optimisation over the component space is performed.</p>']);

for ci = 1:rdata.n_cases
  if isempty(rdata.cases(ci).candidates); continue; end
  p('<h3>Input Case %d</h3>', ci);

  ph('<h4>Candidate Comparison</h4>');
  ph('<table>');
  ph('<tr><th>Rank</th><th>Propulsion</th><th>Propellant</th><th>c<sub>e</sub>&nbsp;(m/s)</th><th>F&nbsp;(N)</th><th>P&nbsp;(W)</th><th>Margin&nbsp;(kg)</th></tr>');
  n_cand = numel(rdata.cases(ci).candidates);
  for ki = 1:n_cand
    cand = rdata.cases(ci).candidates(ki);
    fprintf(fid, '<tr><td>%d</td><td>%s</td><td>%s</td><td>%.0f</td><td>%.5f</td><td>%.0f</td><td>%.2f</td></tr>\n', ...
      ki, cand.propulsion_system, cand.propellant, ...
      cand.c_e, cand.thrust, cand.power_thruster, fnv(cand.masses,'m_margin'));
  end
  ph('</table>');

  fi = find_fig(fig_info, sprintf('fig_candidate_comparison_case%d', ci));
  if ~isempty(fi) && n_cand > 1
    ph('<figure>');
    p('<img src="%s" alt="Candidate comparison, case %d">', fi.path, ci);
    p('<figcaption><strong>Figure.</strong> %s</figcaption>', fi.caption);
    ph('</figure>');
  end

  best = rdata.cases(ci).candidates(1);
  co   = best.components;
  ph('<h4>Selected Hardware &mdash; Rank-1 Candidate</h4>');
  ph('<table>');
  ph('<tr><th>Component</th><th>Name</th><th>Manufacturer</th><th>Notes</th></tr>');
  if isfield(co,'thruster_name') && ~isempty(co.thruster_name)
    fprintf(fid,'<tr><td>Thruster</td><td><code>%s</code></td><td>%s</td><td>&times;%.0f unit(s)</td></tr>\n', ...
      co.thruster_name, safe_f(co,'thruster_company'), safe_n(co,'n_thrusters'));
  else
    ph('<tr><td>Thruster</td><td>(not matched)</td><td>--</td><td>--</td></tr>');
  end
  if isfield(co,'tank_name') && ~isempty(co.tank_name)
    fprintf(fid,'<tr><td>Tank</td><td><code>%s</code></td><td>%s</td><td>&times;%.0f, %.2f&nbsp;kg cluster</td></tr>\n', ...
      co.tank_name, safe_f(co,'tank_company'), safe_n(co,'n_tanks'), safe_n(co,'tank_mass_cluster'));
  else
    ph('<tr><td>Tank</td><td>(not matched)</td><td>--</td><td>--</td></tr>');
  end
  if isfield(co,'ppu_name') && ~isempty(co.ppu_name)
    fprintf(fid,'<tr><td>PPU</td><td><code>%s</code></td><td>%s</td><td>%.1f&nbsp;W, %.2f&nbsp;kg</td></tr>\n', ...
      co.ppu_name, safe_f(co,'ppu_company'), safe_n(co,'ppu_power'), safe_n(co,'ppu_mass'));
  else
    ph('<tr><td>PPU</td><td>(not matched)</td><td>--</td><td>--</td></tr>');
  end
  ph('</table>');
  p(['<p>The rank-1 candidate was selected by the evolutionary search as the ',...
     'individual with the highest mass margin among the converged population. ',...
     'Component matching was performed post-evolution against the ESDC hardware ',...
     'reference database; the rationale for each entry is documented in the ',...
     'source XML attributes (<code>dcep_description</code>).</p>']);
end

%% ==============================================================  8. VERIFICATION
ph('<h2 id="verification">8. Verification, Uncertainty, and Limitations</h2>');
ph('<h3>8.1 Mass Budget Closure</h3>');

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
              fnv(m,'mass_thermal') + fnv(m,'mass_power')     + ...
              fnv(m,'mass_ttc')     + fnv(m,'mass_adc')       + ...
              fnv(m,'mass_propulsion') + fnv(m,'mass_other');
  residual  = m_eff_dry - m_sum_sub;

  p(['<p><strong>Case&nbsp;%d.</strong> Total wet mass: %.2f&nbsp;kg = dry mass ',...
     '%.2f&nbsp;kg + propellant %.2f&nbsp;kg. Effective dry mass after margin ',...
     'deduction: %.2f&nbsp;kg. Sum of distributed subsystem masses: %.2f&nbsp;kg. ',...
     'Budget residual: %.4f&nbsp;kg (%.2f&nbsp;%% of effective dry mass).</p>'], ...
    ci, m_total, m_dry, m_prop, m_eff_dry, m_sum_sub, ...
    abs(residual), 100*abs(residual)/max(m_eff_dry,1e-9));

  if isfield(best.maneuver,'thrust_min_ok')
    if best.maneuver.thrust_min_ok == 1
      p(['<p>The mission time constraint is satisfied by the selected thruster cluster ',...
         '(actual burn time: %.1f&nbsp;ks; minimum thrust: %.6f&nbsp;N).</p>'], ...
        best.maneuver.duration_actual/1e3, best.thrust_min);
    else
      ph('<p class="warning">Warning: the mission time constraint is NOT satisfied by the selected hardware.</p>');
    end
  end
end

ph('<h3>8.2 Uncertainty and Limitations</h3>');
p(['<p>Subsystem mass and power estimates are derived from statistical scaling laws ',...
   'fitted to historical spacecraft data; associated uncertainties are not ',...
   'quantified in this model version. The results are first-order estimates suitable ',...
   'for concept-phase trade studies, not for system-level design reviews.</p>']);
p(['<p>The evolutionary optimisation is stochastic; a fixed random seed (configurable ',...
   'in <code>Simulation_parameters.yaml</code>) is used to ensure reproducibility. ',...
   'Changing the seed may alter the rank ordering of candidates with similar margins.</p>']);

%% ==============================================================  9. CONCLUSIONS
ph('<h2 id="conclusions">9. Conclusions</h2>');

for ci = 1:rdata.n_cases
  miss = rdata.cases(ci).mission;
  if isempty(rdata.cases(ci).candidates); continue; end
  best = rdata.cases(ci).candidates(1);
  m    = best.masses;

  tms_str = 'satisfied';
  if isfield(best.maneuver,'thrust_min_ok') && best.maneuver.thrust_min_ok ~= 1
    tms_str = 'NOT satisfied';
  end
  p(['<p><strong>Case&nbsp;%d.</strong> For a %s spacecraft with m<sub>0</sub>&nbsp;= ',...
     '%.0f&nbsp;kg and &Delta;v&nbsp;= %.0f&nbsp;m/s, the evolutionary search ',...
     'converged on a %s / %s propulsion system with c<sub>e</sub>&nbsp;= %.0f&nbsp;m/s ',...
     'and F&nbsp;= %.5f&nbsp;N. The resulting mass margin of %.2f&nbsp;kg ',...
     '(%.1f&nbsp;%% of total wet mass) represents the best-among-the-evaluated ',...
     'candidates under the applied mass budget model (mode&nbsp;%d, %.0f&nbsp;%% ',...
     'margin fraction). The mission time constraint is %s.</p>'], ...
    ci, miss.sc_type_label, miss.mass, miss.deltav, ...
    best.propulsion_system, best.propellant, best.c_e, best.thrust, ...
    fnv(m,'m_margin'), 100*fnv(m,'m_margin')/miss.mass, ...
    miss.system_scaling_mode, 100*miss.mass_margin_fraction, tms_str);
end
p(['<p>Detailed subsystem design, thermal modelling, power analysis across the ',...
   'eclipse cycle, and propulsion testing are required before these results ',...
   'can be used as budgets for system-level design reviews.</p>']);

%% ==============================================================  A. REPRODUCIBILITY
ph('<h2 id="reproducibility">Appendix A: Reproducibility</h2>');
ph('<h3>Reproduction Commands</h3>');
ph('<pre>');
p('# Run the analysis (from the ESDC repository root):');
p('octave --eval "ESDC(%d); exit;"', rdata.session_id);
p('');
p('# Generate this report (default: PDF):');
p('esdc_report.bat %d', rdata.session_id);
p('');
p('# Generate HTML or LaTeX source:');
p('esdc_report.bat %d html', rdata.session_id);
p('esdc_report.bat %d tex', rdata.session_id);
ph('</pre>');

ph('<h3>Input Files</h3>');
ph('<table>');
ph('<tr><th>File</th><th>Role</th></tr>');
ph('<tr><td><code>Input/ESDC_Input.yaml</code> (or .xml)</td><td>Mission design constraints</td></tr>');
ph('<tr><td><code>Input/ESDC_Simulation_parameters.yaml</code></td><td>Solver and output settings</td></tr>');
ph('<tr><td><code>Database/ESDC_Reference_Data_Systems.yaml</code></td><td>Hardware component database</td></tr>');
ph('<tr><td><code>Database/model_DOF.yaml</code></td><td>Evolutionary search space definition</td></tr>');
ph('</table>');

ph('<h3>Key Implementation Locations</h3>');
ph('<table>');
ph('<tr><th>Function</th><th>File</th></tr>');
ph('<tr><td>Top-level entry point</td><td><code>ESDC.m</code></td></tr>');
ph('<tr><td>Mission input processing</td><td><code>Code/Input/input_processing.m</code></td></tr>');
ph('<tr><td>Subsystem mass scaling</td><td><code>Code/Scaling/SMAD_scalings.m</code></td></tr>');
ph('<tr><td>Evolutionary optimisation</td><td><code>Code/Evolver/evolver.m</code></td></tr>');
ph('<tr><td>Component selection</td><td><code>Code/Analysis/select_components.m</code></td></tr>');
ph('<tr><td>XML output generation</td><td><code>Code/Output/output_XML_generation.m</code></td></tr>');
ph('<tr><td>Report generation</td><td><code>Code/Output/ESDC_report.m</code></td></tr>');
ph('</table>');

ph('</body>');
ph('</html>');

fclose(fid);
fprintf('HTML report written to: %s\n', html_path);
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
if isfield(s, field) && isnumeric(s.(field)) && isfinite(s.(field)); v = s.(field); else; v = 0; end
end

function fi = find_fig(fig_info, label)
fi = [];
for k = 1:numel(fig_info)
  if strcmp(fig_info(k).label, label); fi = fig_info(k); return; end
end
end
