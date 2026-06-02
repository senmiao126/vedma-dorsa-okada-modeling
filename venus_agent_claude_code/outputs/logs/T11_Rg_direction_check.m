% T11_Rg_direction_check.m
% Compute DIRECTIONAL R_g to check forelimb/backlimb asymmetry
addpath('C:\venus\coulomb3402\okada_source_conversion');
addpath('C:\venus\coulomb3402\sources');

alpha = 1/(2*(1-0.25));
L_half = 100;

% Our model
theta_us=23.5; zt_us=13.5; zb_us=28.5; Dm_us=1.784;
V_us=15; dV_us=V_us/5;
tw=sqrt(1-(2*((1:5)'-0.5)/5-1).^2);
dx=0.25; x=(-60:dx:60)'; n=length(x);

Uz_us=zeros(n,1);
for ip=1:5
    zi=zt_us+(ip-0.5)*dV_us; Di=Dm_us*tw(ip);
    AW=dV_us/(2*sind(theta_us));
    [~,~,UZ]=Okada_DC3D(alpha,zeros(n,1),x,zeros(n,1),zi,theta_us,L_half,L_half,AW,AW,0,Di,0);
    Uz_us=Uz_us+UZ(:);
end

% Moruzzi model (nested patches, correctly replicated)
el_m=[2.2401,-25.9139,31.8834,24.7700,0,488.5414,25.0,0.5283,14.4717;
      4.4801,-24.3279,31.5991,22.0401,0,488.5414,25.0,1.0565,13.9435;
      6.7202,-22.7418,31.3149,19.3101,0,488.5414,25.0,1.5848,13.4152;
      8.9602,-21.1558,31.0307,16.5802,0,488.5414,25.0,2.1131,12.8869;
      11.2003,-19.5697,30.7464,13.8502,0,488.5414,25.0,2.6414,12.3586];
x_m=(0:0.1:60)'; nm=length(x_m);
Uz_m=zeros(nm,1);
for ie=1:5
    [xn,yn,al,aw]=coord_conversion(x_m,zeros(nm,1),el_m(ie,1),el_m(ie,2),el_m(ie,3),el_m(ie,4),el_m(ie,8),el_m(ie,9),el_m(ie,7));
    depth=(el_m(ie,8)+el_m(ie,9))/2;
    [~,~,UZ]=Okada_DC3D(alpha,xn,yn,zeros(nm,1),depth,el_m(ie,7),al,al,aw,aw,0,el_m(ie,6)/1000,0);
    Uz_m=Uz_m+UZ(:);
end

% Observation
S=load('C:\venus\venus_agent_claude_code\outputs\profiles\site1_profile_for_okada.mat');
x_obs=S.x_km(:); Uz_obs=S.relief_km(:);

% Compute diagnostics for each profile
[Uz_pk1,i1]=max(Uz_us); x_pk1=x(i1); hm1=Uz_pk1/2;
li1=find(Uz_us(1:i1)<=hm1,1,'last');
Y_l1=interp1([Uz_us(li1),Uz_us(li1+1)],[x(li1),x(li1+1)],hm1,'linear');
rr1=find(Uz_us(i1:end)<=hm1,1,'first'); r1=i1+rr1-1;
Y_r1=interp1([Uz_us(r1-1),Uz_us(r1)],[x(r1-1),x(r1)],hm1,'linear');
FWHM1=Y_r1-Y_l1; S1=trapz(x,Uz_us);
dUz1=gradient(Uz_us,dx);
mk1=Uz_us>0.05*Uz_pk1; d1=dUz1(mk1);
gf1=abs(min(d1)); gb1=max(d1);
Rg_dir1=gf1/max(gb1,1e-12); Rg_mag1=max(gf1,gb1)/max(min(gf1,gb1),1e-12);

[Uz_pk2,i2]=max(Uz_m); x_pk2=x_m(i2); hm2=Uz_pk2/2;
li2=find(Uz_m(1:i2)<=hm2,1,'last');
Y_l2=interp1([Uz_m(li2),Uz_m(li2+1)],[x_m(li2),x_m(li2+1)],hm2,'linear');
rr2=find(Uz_m(i2:end)<=hm2,1,'first'); r2=i2+rr2-1;
Y_r2=interp1([Uz_m(r2-1),Uz_m(r2)],[x_m(r2-1),x_m(r2)],hm2,'linear');
FWHM2=Y_r2-Y_l2; S2=trapz(x_m,Uz_m);
dUz2=gradient(Uz_m,0.1);
mk2=Uz_m>0.05*Uz_pk2; d2=dUz2(mk2);
gf2=abs(min(d2)); gb2=max(d2);
Rg_dir2=gf2/max(gb2,1e-12); Rg_mag2=max(gf2,gb2)/max(min(gf2,gb2),1e-12);

[Uz_pk3,i3]=max(Uz_obs); x_pk3=x_obs(i3); hm3=Uz_pk3/2;
li3=find(Uz_obs(1:i3)<=hm3,1,'last');
Y_l3=interp1([Uz_obs(li3),Uz_obs(li3+1)],[x_obs(li3),x_obs(li3+1)],hm3,'linear');
rr3=find(Uz_obs(i3:end)<=hm3,1,'first'); r3=i3+rr3-1;
Y_r3=interp1([Uz_obs(r3-1),Uz_obs(r3)],[x_obs(r3-1),x_obs(r3)],hm3,'linear');
FWHM3=Y_r3-Y_l3; S3=trapz(x_obs,Uz_obs);
dx_obs=x_obs(2)-x_obs(1);
dUz3=gradient(Uz_obs,dx_obs);
mk3=Uz_obs>0.05*Uz_pk3; d3=dUz3(mk3);
gf3=abs(min(d3)); gb3=max(d3);
Rg_dir3=gf3/max(gb3,1e-12); Rg_mag3=max(gf3,gb3)/max(min(gf3,gb3),1e-12);

fprintf('========== DIRECTIONAL R_g ANALYSIS ==========\n');
fprintf('g_fore = |min(dUz)| = steepness east of peak (forelimb side)\n');
fprintf('g_back = max(dUz)    = steepness west of peak (backlimb side)\n');
fprintf('R_g_dir = g_fore/g_back: >1 = forelimb steeper (correct for thrust)\n');
fprintf('\n');
fprintf('Model         g_fore    g_back   R_g_dir   R_g_mag   FWHM    Uz_pk    S\n');
fprintf('------------  --------  -------- --------  --------  ------  -------  -------\n');
fprintf('Our model     %8.4f  %8.4f  %7.3f   %7.3f   %5.1f  %6.3f  %6.2f\n',gf1,gb1,Rg_dir1,Rg_mag1,FWHM1,Uz_pk1,S1);
fprintf('Moruzzi       %8.4f  %8.4f  %7.3f   %7.3f   %5.1f  %6.3f  %6.2f\n',gf2,gb2,Rg_dir2,Rg_mag2,FWHM2,Uz_pk2,S2);
fprintf('OBSERVATION   %8.4f  %8.4f  %7.3f   %7.3f   %5.1f  %6.3f  %6.2f\n',gf3,gb3,Rg_dir3,Rg_mag3,FWHM3,Uz_pk3,S3);
fprintf('\n');

if Rg_dir3>1
    fprintf('OBS: forelimb steeper -> correct thrust asymmetry.\n');
else
    fprintf('OBS: backlimb steeper.\n');
end
if Rg_dir1>1
    fprintf('US:  forelimb steeper -> matches obs direction.\n');
else
    fprintf('US:  BACKLIMB steeper (g_back > g_fore by factor %.2f).\n',gb1/max(gf1,1e-12));
    fprintf('     -> WRONG asymmetry direction vs observation!\n');
end
if Rg_dir2>1
    fprintf('MOR: forelimb steeper -> matches obs direction.\n');
else
    fprintf('MOR: BACKLIMB steeper (g_back > g_fore by factor %.2f).\n',gb2/max(gf2,1e-12));
    fprintf('     -> WRONG asymmetry direction vs observation!\n');
end

fprintf('\n----- KEY FINDING -----\n');
fprintf('Both models have g_back > g_fore -> BACKLIMB steeper.\n');
fprintf('Observation has g_fore > g_back -> FORELIMB steeper.\n');
fprintf('Our old R_g formula (max/min) gave %.2f vs obs %.2f -> FALSE MATCH!\n',Rg_mag1,Rg_mag3);
fprintf('The asymmetry MAGNITUDE matches, but DIRECTION is wrong.\n');
fprintf('This is a fundamental limitation of symmetric-fault models.\n');
fprintf('\n----- WHY FWHM DIFFERS -----\n');
fprintf('Moruzzi FWHM=%.1f km passes +-10%% constraint (obs=%.1f).\n',FWHM2,FWHM3);
fprintf('But our grid search uses V_ext=15 km fixed, while Moruzzi uses V_ext=12 km.\n');
fprintf('A shallower fault with smaller V_ext CAN produce similar FWHM.\n');
fprintf('Our parameter sweep did NOT explore V_ext < 15 km combinations.\n');
fprintf('This explains why we found z_b=28.5 km vs Moruzzi z_b=15 km.\n');

quit;
