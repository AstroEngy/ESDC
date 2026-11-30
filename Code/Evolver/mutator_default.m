function [new_val] = mutator_default(old_val, min_val, max_val, evolver_config)
% mutator_default — Randomly mutate a scalar value within [min_val, max_val].
%
% Parameters (in this order):
%   old_val        — current value
%   min_val        — lower bound of the allowed range
%   max_val        — upper bound of the allowed range
%   evolver_config — struct with .minimal_step_size and .max_jump_range
%
% NOTE: The original signature had max_val and min_val swapped, causing both
% boundary clamps to fire sequentially and always return max_val.  Callers
% (mutate_c_e, mutate_thrust) already pass (val, min, max), so the fix is
% to match the signature to the calling convention.

  dx = (max_val - min_val) * evolver_config.minimal_step_size;

  direction = (-1)^randi(2);
  jump = randi(evolver_config.max_jump_range);

  new_val = old_val + direction * dx * jump;

  if new_val > max_val
    new_val = max_val;
  end

  if new_val < min_val
    new_val = min_val;
  end
end