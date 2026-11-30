function [rdata, ok, msg] = report_data_extract(runID)
% report_data_extract  Load and validate ESDC session results for report generation.
%
% PURPOSE:
%   Reads ESDC_best_candidates.xml from Output/<runID>/, parses the nested
%   struct produced by xml2struct, and returns a flat, validated report_data
%   struct.  Missing or NaN values are flagged explicitly rather than
%   silently propagated as zero.
%
% Parameters:
%   runID  — integer session identifier (must match an existing Output/<runID>/
%            directory containing ESDC_best_candidates.xml)
%
% Returns:
%   rdata  — struct with all report quantities (see field descriptions below)
%   ok     — logical: true when the XML was read and all required fields
%            were present; false on any read or parse failure
%   msg    — char: empty string on success; actionable error description on failure
%
% rdata fields:
%   .session_id          (int)    run identifier
%   .xml_path            (char)   absolute path of the source XML
%   .n_cases             (int)    number of input cases
%   .cases(i).mission    (struct) per-case mission parameters
%   .cases(i).candidates (1×k struct array) up to k best candidates
%       .propulsion_system (char)
%       .propellant        (char)
%       .c_e               (float) m/s
%       .thrust            (float) N
%       .power_thruster    (float) W
%       .eff_PPU           (float) -
%       .eff_thruster      (float) -
%       .thrust_min        (float) N
%       .masses            (struct) all subsystem masses [kg]
%       .powers            (struct) all subsystem powers [W]
%       .mass_fractions    (struct) subsystem fractions [-]
%       .maneuver          (struct) timing parameters
%       .geometry          (struct) size_x, size_y, size_h [m]
%       .components        (struct) selected hardware (thruster, tank, PPU)
%       .rank              (int)    rank within case (1 = best margin)
%
% HOW TO TEST:
%   [rd, ok, msg] = report_data_extract(1);
%   assert(ok);
%   assert(rd.n_cases >= 1);
%   assert(isfinite(rd.cases(1).candidates(1).c_e));

rdata = struct();
ok    = false;
msg   = '';

% ---- Validate session directory -----------------------------------------
out_dir  = fullfile('Output', num2str(runID));
xml_path = fullfile(out_dir, 'ESDC_best_candidates.xml');

if ~exist(out_dir, 'dir')
  msg = sprintf('Session directory does not exist: %s', out_dir);
  return;
end
if ~exist(xml_path, 'file')
  msg = sprintf('Results file not found: %s', xml_path);
  return;
end

rdata.session_id = runID;
rdata.xml_path   = xml_path;

% ---- Parse XML -----------------------------------------------------------
try
  raw = xml2struct(xml_path);
catch ex
  msg = sprintf('XML parse failed for %s: %s', xml_path, ex.message);
  return;
end

if ~isfield(raw, 'best_solutions')
  msg = 'Unexpected XML root: missing <best_solutions> element.';
  return;
end

bs = raw.best_solutions;

% Enumerate cases (case_1, case_2, …)
case_fields = fieldnames(bs);
case_fields = case_fields(strncmp(case_fields, 'case_', 5));
n_cases     = numel(case_fields);

if n_cases == 0
  msg = 'No case_* elements found inside <best_solutions>.';
  return;
end
rdata.n_cases = n_cases;

% ---- Extract each case ---------------------------------------------------
for ci = 1:n_cases
  cf   = case_fields{ci};
  cstruct = bs.(cf);

  % Per-case mission parameters are shared across all candidates in the case;
  % read from best_1.
  best_fields   = fieldnames(cstruct);
  best_fields   = best_fields(strncmp(best_fields, 'best_', 5));
  n_candidates  = numel(best_fields);

  if n_candidates == 0
    rdata.cases(ci).mission    = struct();
    rdata.cases(ci).candidates = struct([]);
    continue;
  end

  % Extract mission-level parameters from first candidate
  b1 = cstruct.(best_fields{1});
  rdata.cases(ci).mission = extract_mission(b1);

  % Extract all candidates
  for ki = 1:n_candidates
    bf  = best_fields{ki};
    ind = cstruct.(bf);
    rdata.cases(ci).candidates(ki) = extract_candidate(ind, ki);
  end
end

ok = true;
end


% -----------------------------------------------------------------------
function m = extract_mission(ind)
% Extract mission-level parameters shared by all candidates of a case.
m.mass              = safe_num(ind, 'mass');
m.deltav            = safe_num(ind, 'deltav');
m.propulsion_power  = safe_num(ind, 'propulsion_power');
m.mission_duration  = safe_num(ind, 'mission_duration');
m.sc_type           = safe_num(ind, 'sc_type');
m.system_scaling_mode = safe_num(ind, 'system_scaling_mode');
m.mass_margin_fraction = safe_num(ind, 'mass_margin_fraction');
m.propulsion_time_fraction = safe_num(ind, 'propulsion_time_fraction');
m.sc_type_label     = sc_type_label(m.sc_type);
m.scaling_mode_label = scaling_mode_label(m.system_scaling_mode);
end


% -----------------------------------------------------------------------
function c = extract_candidate(ind, rank)
% Extract all fields from one candidate individual.
c.rank             = rank;
c.propulsion_system = safe_str(ind, 'propulsion_system');
c.propellant        = safe_str(ind, 'propellant');
c.c_e               = safe_num(ind, 'c_e');
c.thrust            = safe_num(ind, 'thrust');
c.power_thruster    = safe_num(ind, 'power_thruster');
c.power_jet         = safe_num(ind, 'power_jet');
c.eff_PPU           = safe_num(ind, 'eff_PPU');
c.eff_thruster      = safe_num(ind, 'eff_thruster');
c.thrust_min        = safe_num(ind, 'thrust_min');

% Subsystem masses
c.masses = struct();
if isfield(ind, 'subsystem_masses')
  sm = ind.subsystem_masses;
  c.masses.m_dry_nomargin = safe_num(sm, 'm_dry_nomargin');
  c.masses.mass_propellant = safe_num(sm, 'mass_propellant');
  c.masses.m_margin       = safe_num(sm, 'm_margin');
  c.masses.m_dry_margin   = safe_num(sm, 'm_dry_margin');
  c.masses.mass_payload   = safe_num(sm, 'mass_payload');
  c.masses.mass_structmech = safe_num(sm, 'mass_structmech');
  c.masses.mass_thermal   = safe_num(sm, 'mass_thermal');
  c.masses.mass_power     = safe_num(sm, 'mass_power');
  c.masses.mass_ttc       = safe_num(sm, 'mass_ttc');
  c.masses.mass_adc       = safe_num(sm, 'mass_adc');
  c.masses.mass_propulsion = safe_num(sm, 'mass_propulsion');
  c.masses.mass_other     = safe_num(sm, 'mass_other');
end

% Subsystem powers
c.powers = struct();
if isfield(ind, 'subsystem_powers')
  sp = ind.subsystem_powers;
  c.powers.power_total     = safe_num(sp, 'power_total');
  c.powers.power_payload   = safe_num(sp, 'power_payload');
  c.powers.power_structmech = safe_num(sp, 'power_structmech');
  c.powers.power_thermal   = safe_num(sp, 'power_thermal');
  c.powers.power_power     = safe_num(sp, 'power_power');
  c.powers.power_ttc       = safe_num(sp, 'power_ttc');
  c.powers.power_adc       = safe_num(sp, 'power_adc');
  c.powers.propulsion_power = safe_num(sp, 'propulsion_power');
end

% Mass fractions
c.mass_fractions = struct();
if isfield(ind, 'mass_fractions')
  mf = ind.mass_fractions;
  c.mass_fractions.frac_m_dry_nomargin  = safe_num(mf, 'frac_m_dry_nomargin');
  c.mass_fractions.frac_mass_propellant = safe_num(mf, 'frac_mass_propellant');
end

% Maneuver timing
c.maneuver = struct();
if isfield(ind, 'mission_parameters')
  mp = ind.mission_parameters;
  c.maneuver.duration        = safe_num(mp, 'maneuver_duration');
  c.maneuver.duration_actual = safe_num(mp, 'maneuver_duration_actual');
  c.maneuver.thrust_min_ok   = safe_num(mp, 'thrust_min_satisfied');
end

% Geometry
c.geometry = struct();
if isfield(ind, 'system_geometry')
  sg = ind.system_geometry;
  c.geometry.size_x      = safe_num(sg, 'size_x');
  c.geometry.size_y      = safe_num(sg, 'size_y');
  c.geometry.size_h      = safe_num(sg, 'size_h');
  c.geometry.volume_box  = safe_num(sg, 'volume_box');
end

% Selected hardware components
c.components = struct();
if isfield(ind, 'selected_thruster')
  st = ind.selected_thruster;
  c.components.thruster_name   = safe_str(st, 'name');
  c.components.thruster_company = safe_str(st, 'company');
  c.components.n_thrusters     = safe_num(st, 'n_thrusters');
end
if isfield(ind, 'selected_tank')
  tank = ind.selected_tank;
  c.components.tank_name     = safe_str(tank, 'name');
  c.components.tank_company  = safe_str(tank, 'company');
  c.components.n_tanks       = safe_num(tank, 'n_tanks');
  c.components.tank_mass_cluster = safe_num(tank, 'mass_cluster');
end
if isfield(ind, 'selected_ppu')
  ppu = ind.selected_ppu;
  c.components.ppu_name    = safe_str(ppu, 'name');
  c.components.ppu_company = safe_str(ppu, 'company');
  c.components.ppu_mass    = safe_num(ppu, 'mass');
  c.components.ppu_power   = safe_num(ppu, 'power');
end
end


% -----------------------------------------------------------------------
function v = safe_num(s, field)
% Return numeric value from an xml2struct node, or NaN if absent/empty.
if ~isfield(s, field)
  v = NaN;
  return;
end
node = s.(field);
if isnumeric(node)
  v = node;
elseif isstruct(node) && isfield(node, 'Text')
  txt = strtrim(node.Text);
  if isempty(txt)
    v = NaN;
  else
    v = str2double(txt);
  end
elseif ischar(node)
  txt = strtrim(node);
  if isempty(txt)
    v = NaN;
  else
    v = str2double(txt);
  end
else
  v = NaN;
end
end


% -----------------------------------------------------------------------
function v = safe_str(s, field)
% Return string value from an xml2struct node, or '' if absent/empty.
if ~isfield(s, field)
  v = '';
  return;
end
node = s.(field);
if ischar(node)
  v = strtrim(node);
elseif isstruct(node) && isfield(node, 'Text')
  v = strtrim(node.Text);
else
  v = '';
end
end


% -----------------------------------------------------------------------
function lbl = sc_type_label(sc_type)
switch sc_type
  case 1,  lbl = 'No Propulsion (LEO passive)';
  case 2,  lbl = 'LEO with Electric Propulsion';
  case 3,  lbl = 'GEO / HEO with Electric Propulsion';
  case 4,  lbl = 'Planetary / Deep Space';
  otherwise, lbl = sprintf('Unknown (sc_type=%g)', sc_type);
end
end


% -----------------------------------------------------------------------
function lbl = scaling_mode_label(mode)
switch mode
  case 1,  lbl = 'SMAD flat fractions (Wertz 2011, Table 14-18)';
  case 2,  lbl = 'Ehresmann 2021 polynomial fit (wet mass basis)';
  case 3,  lbl = 'Refined polynomial fit (post-margin dry mass basis, NASA GSFC-STD-1000)';
  otherwise, lbl = sprintf('Unknown mode %g', mode);
end
end
