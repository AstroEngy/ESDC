function fig_info = report_figures(rdata, out_dir)
% report_figures  Generate and save all figures for an ESDC session report.
%
% PURPOSE:
%   Produces PNG figures from the structured report data returned by
%   report_data_extract.  All figures are saved to out_dir using the
%   existing plot_export infrastructure.  Figure handles are closed after
%   export to avoid leaking graphics state between calls.
%
% Parameters:
%   rdata   — struct returned by report_data_extract (see that function)
%   out_dir — char: session output directory (e.g. 'Output/1')
%
% Returns:
%   fig_info — struct array with one element per generated figure:
%       .path     (char)  path to the PNG file, relative to out_dir
%       .label    (char)  short identifier used in LaTeX \includegraphics
%       .caption  (char)  full figure caption for the report
%       .width    (char)  suggested LaTeX width ('0.9\textwidth', etc.)
%
% Figures generated:
%   1. Mass budget bar chart for the best candidate of each case.
%   2. Power budget bar chart for the best candidate of each case.
%   3. Subsystem mass fractions (scaling law output) for the best candidate.
%   4. Propulsion candidate comparison (if n_candidates > 1).
%
% HOW TO TEST:
%   rd = report_data_extract(1);
%   fi = report_figures(rd, 'Output/1');
%   assert(~isempty(fi));
%   assert(exist(fullfile('Output/1', fi(1).path), 'file') == 2);

fig_info = struct('path', {}, 'label', {}, 'caption', {}, 'width', {});

st = plot_style();
% Force PNG export for report figures; PDF disabled by default in Octave
st.export.formats     = {'png'};
st.export.png_dpi     = 200;
st.export.pdf_enabled = false;

if ~exist(out_dir, 'dir')
  mkdir(out_dir);
end

% ---- Figure 1: Mass budget (per case, best candidate) --------------------
for ci = 1:rdata.n_cases
  if isempty(rdata.cases(ci).candidates)
    continue;
  end
  cand  = rdata.cases(ci).candidates(1);
  m     = cand.masses;

  labels = {'Payload', 'Structure', 'Thermal', 'Power', 'TTC', 'ADCS', 'Propulsion', 'Propellant', 'Other', 'Margin'};
  values = [
    safe_val(m, 'mass_payload'),
    safe_val(m, 'mass_structmech'),
    safe_val(m, 'mass_thermal'),
    safe_val(m, 'mass_power'),
    safe_val(m, 'mass_ttc'),
    safe_val(m, 'mass_adc'),
    safe_val(m, 'mass_propulsion'),
    safe_val(m, 'mass_propellant'),
    safe_val(m, 'mass_other'),
    safe_val(m, 'm_margin'),
  ];

  % Remove entries with NaN or zero
  valid  = isfinite(values) & values > 0;
  labels = labels(valid);
  values = values(valid);

  if isempty(values)
    continue;
  end

  fig = figure('Visible', 'off', 'Color', [1 1 1], ...
               'Units', 'centimeters', ...
               'Position', [2, 2, st.fig.width_double_cm, st.fig.height_cm + 2]);
  ax  = axes('Parent', fig);

  barh(ax, values, 'FaceColor', st.palette(1,:));

  set(ax, 'YTick', 1:numel(labels), 'YTickLabel', labels, ...
      'FontName', st.font.family, 'FontSize', st.font.size_tick, ...
      'Box', 'off');
  xlabel(ax, 'Mass / kg', 'FontName', st.font.family, 'FontSize', st.font.size_axis_label);

  if st.grid.on; grid(ax, 'on'); end

  total_mass = safe_val(rdata.cases(ci).mission, 'mass');
  cap_str = sprintf('Subsystem mass distribution for input case %d, rank-1 candidate. Total system mass: %.1f kg.', ci, total_mass);
  lbl_str = sprintf('fig_mass_budget_case%d', ci);
  rel_path = [lbl_str '.png'];
  abs_path = fullfile(out_dir, lbl_str);

  plot_export(fig, abs_path, st);
  close(fig);

  entry.path    = rel_path;
  entry.label   = lbl_str;
  entry.caption = cap_str;
  entry.width   = '0.85\textwidth';
  fig_info(end+1) = entry;
end

% ---- Figure 2: Power budget (per case, best candidate) ------------------
for ci = 1:rdata.n_cases
  if isempty(rdata.cases(ci).candidates)
    continue;
  end
  cand  = rdata.cases(ci).candidates(1);
  pw    = cand.powers;

  labels = {'Payload', 'Structure', 'Thermal', 'Power Sys.', 'TTC', 'ADCS', 'Propulsion'};
  values = [
    safe_val(pw, 'power_payload'),
    safe_val(pw, 'power_structmech'),
    safe_val(pw, 'power_thermal'),
    safe_val(pw, 'power_power'),
    safe_val(pw, 'power_ttc'),
    safe_val(pw, 'power_adc'),
    safe_val(pw, 'propulsion_power'),
  ];

  valid  = isfinite(values) & values > 0;
  labels = labels(valid);
  values = values(valid);

  if isempty(values)
    continue;
  end

  fig = figure('Visible', 'off', 'Color', [1 1 1], ...
               'Units', 'centimeters', ...
               'Position', [2, 2, st.fig.width_double_cm, st.fig.height_cm + 2]);
  ax  = axes('Parent', fig);

  barh(ax, values, 'FaceColor', st.palette(2,:));

  set(ax, 'YTick', 1:numel(labels), 'YTickLabel', labels, ...
      'FontName', st.font.family, 'FontSize', st.font.size_tick, ...
      'Box', 'off');
  xlabel(ax, 'Power / W', 'FontName', st.font.family, 'FontSize', st.font.size_axis_label);

  if st.grid.on; grid(ax, 'on'); end

  cap_str = sprintf('Subsystem power distribution for input case %d, rank-1 candidate.', ci);
  lbl_str = sprintf('fig_power_budget_case%d', ci);
  rel_path = [lbl_str '.png'];
  abs_path = fullfile(out_dir, lbl_str);

  plot_export(fig, abs_path, st);
  close(fig);

  entry.path    = rel_path;
  entry.label   = lbl_str;
  entry.caption = cap_str;
  entry.width   = '0.85\textwidth';
  fig_info(end+1) = entry;
end

% ---- Figure 3: Candidate comparison (multi-candidate bar plot) -----------
for ci = 1:rdata.n_cases
  cands = rdata.cases(ci).candidates;
  n_cand = numel(cands);
  if n_cand < 2
    continue;
  end

  % Compare mass margin (fitness criterion) across candidates
  margins = zeros(1, n_cand);
  tech_labels = cell(1, n_cand);
  for ki = 1:n_cand
    margins(ki) = safe_val(cands(ki).masses, 'm_margin');
    prop = cands(ki).propulsion_system;
    prop_f = cands(ki).propellant;
    tech_labels{ki} = sprintf('%s\n%s', prop, prop_f);
  end

  valid = isfinite(margins);
  if sum(valid) < 2
    continue;
  end

  fig = figure('Visible', 'off', 'Color', [1 1 1], ...
               'Units', 'centimeters', ...
               'Position', [2, 2, st.fig.width_double_cm, st.fig.height_cm]);
  ax  = axes('Parent', fig);

  bar(ax, margins(valid), 'FaceColor', st.palette(1,:));
  set(ax, 'XTick', 1:sum(valid), 'XTickLabel', tech_labels(valid), ...
      'FontName', st.font.family, 'FontSize', st.font.size_tick, ...
      'Box', 'off');
  ylabel(ax, 'Mass margin / kg', 'FontName', st.font.family, 'FontSize', st.font.size_axis_label);

  if st.grid.on; grid(ax, 'on'); end

  cap_str = sprintf('Mass margin comparison across the %d best candidates for input case %d, ranked in descending order.', sum(valid), ci);
  lbl_str = sprintf('fig_candidate_comparison_case%d', ci);
  rel_path = [lbl_str '.png'];
  abs_path = fullfile(out_dir, lbl_str);

  plot_export(fig, abs_path, st);
  close(fig);

  entry.path    = rel_path;
  entry.label   = lbl_str;
  entry.caption = cap_str;
  entry.width   = '0.85\textwidth';
  fig_info(end+1) = entry;
end

% ---- Figure 4: Subsystem mass fractions (scaling law output) -----------
% Shows the fraction of total wet mass attributed to each subsystem for the
% rank-1 candidate.  This is the direct output of the active scaling law
% for this design point; it illustrates which subsystems drive the budget.
for ci = 1:rdata.n_cases
  if isempty(rdata.cases(ci).candidates)
    continue;
  end
  miss  = rdata.cases(ci).mission;
  cand  = rdata.cases(ci).candidates(1);
  m     = cand.masses;
  total = miss.mass;

  subsys_labels = {'Payload', 'Structure', 'Thermal', 'Power Sys.', ...
                   'TT&C', 'ADCS', 'Propulsion', 'Propellant', 'Margin'};
  fracs = [
    safe_val(m,'mass_payload')    / total;
    safe_val(m,'mass_structmech') / total;
    safe_val(m,'mass_thermal')    / total;
    safe_val(m,'mass_power')      / total;
    safe_val(m,'mass_ttc')        / total;
    safe_val(m,'mass_adc')        / total;
    safe_val(m,'mass_propulsion') / total;
    safe_val(m,'mass_propellant') / total;
    safe_val(m,'m_margin')        / total;
  ];

  valid  = isfinite(fracs) & fracs > 0;
  if sum(valid) == 0; continue; end
  labels_v = subsys_labels(valid);
  fracs_v  = fracs(valid);

  [fracs_v, si] = sort(fracs_v, 'descend');
  labels_v = labels_v(si);

  fig = figure('Visible', 'off', 'Color', [1 1 1], ...
               'Units', 'centimeters', ...
               'Position', [2, 2, st.fig.width_double_cm, st.fig.height_cm + 2]);
  ax  = axes('Parent', fig);

  barh(ax, fracs_v * 100, 'FaceColor', st.palette(3,:));
  set(ax, 'YTick', 1:numel(labels_v), 'YTickLabel', labels_v, ...
      'FontName', st.font.family, 'FontSize', st.font.size_tick, 'Box', 'off');
  xlabel(ax, 'Mass fraction of total wet mass / %', ...
      'FontName', st.font.family, 'FontSize', st.font.size_axis_label);

  mode_lbl = miss.scaling_mode_label;
  title(ax, ['Scaling mode: ' mode_lbl], ...
      'FontName', st.font.family, 'FontSize', st.font.size_annotation, ...
      'Interpreter', 'none');

  if st.grid.on; grid(ax, 'on'); end

  cap_str = sprintf(['Subsystem mass fractions (percentage of total wet mass) for ',...
    'the rank-1 candidate of input case %d, derived from the active scaling law ',...
    '(mode %d: %s). A design margin of %.0f percent of effective dry mass is ',...
    'deducted before subsystem allocation.'], ...
    ci, miss.system_scaling_mode, mode_lbl, 100*miss.mass_margin_fraction);
  lbl_str  = sprintf('fig_scaling_fractions_case%d', ci);
  rel_path = [lbl_str '.png'];
  abs_path = fullfile(out_dir, lbl_str);

  plot_export(fig, abs_path, st);
  close(fig);

  entry.path    = rel_path;
  entry.label   = lbl_str;
  entry.caption = cap_str;
  entry.width   = '0.85\textwidth';
  fig_info(end+1) = entry;
end

end


% -----------------------------------------------------------------------
function v = safe_val(s, field)
% Extract scalar numeric from struct field; return 0 if absent or NaN.
if isstruct(s) && isfield(s, field)
  v = s.(field);
  if ~isnumeric(v) || ~isfinite(v)
    v = 0;
  end
else
  v = 0;
end
end
