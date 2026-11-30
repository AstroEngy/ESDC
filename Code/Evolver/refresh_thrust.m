function thrust = refresh_thrust(individual_data)
  power_jet   = individual_data.power_jet;
  c_e         = individual_data.c_e;
  
  if size(c_e,2)>1
    warning('refresh_thrust:vector_c_e', 'c_e is a vector of length %d; using first element', size(c_e,2));
    c_e = c_e(1);
  end
  if isnan(c_e) || c_e <= 0
    thrust = NaN;
    return;
  end
  thrust      = 2*power_jet/c_e; 
end
