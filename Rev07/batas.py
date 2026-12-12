"""Follow-up sensitivity study. Uses training parameters only."""
from latihan import test,save
if __name__=='__main__':
 rows=[]
 for v in (.30,.25,.20):
  for name,r,th,h in [('base',10,.4,.08),('tune',4.7,.29,.065)]:
   row,_=test((f'EX_{name}_{v}',180,0,v,47,1.15,r,th,h,5.07))
   rows.append(row)
 save('batas.csv','ID phase_deg noise_Vpk drive_Vpk Cenv_pF Ct_ratio Rdis_kohm Vt Vh start_us history pattern decoded RF_peak_V ENV_ripple_V fall_V rise_V max_fall_ns max_rise_ns missing_window extra_window first_mismatch_us idle verdict',rows)
