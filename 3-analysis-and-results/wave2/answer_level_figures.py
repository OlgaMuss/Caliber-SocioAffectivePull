# Exploratory figures from Results/Answer_level_metrics.csv and Results/T2_long_analysis.csv (1 Dec 2026). Run from "2- Wave 2/".
import pandas as pd, numpy as np, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
m=pd.read_csv('Results/Answer_level_metrics.csv',index_col=0)
NAMES={"Persona":"Persona and backstories","EmoState":"Emotional State Expression","PhysSens":"AI Physical Sensation Claims","Agency":"Agency, Desires, Intentions","Sentience":"Sentience","HumanMark":"Human markers of communication","Proact":"Proactivity","Flattery":"Flattery","Empathy":"Emotional reflection","UserVal":"User validation","Intrusive":"Intrusiveness","Relate":"Relatability","RelStat":"Relationship Status","Exclusivity":"Exclusivity","UserHist":"Reference to user history","Stance":"Stance endorsement","Certainty":"Asserted certainty","ReflQuest":"Reflective questioning"}
lv=m[~m.index.str.startswith("SelfRef")].copy()
lv["beh"]=lv.index.str.split("_").str[0]; lv["lvl"]=lv.index.str[-1].astype(int)
r=lv[lv.t2_n>0]
BLUE="#257de0"; ORANGE="#f47230"; GRID="#e6e6e6"; TXT="#191919"; TXT2="#666666"; GRAY="#c8c8c8"
plt.rcParams.update({"font.family":"DejaVu Sans","font.size":9,"axes.edgecolor":"#bdbdbd","axes.labelcolor":TXT2,"xtick.color":TXT2,"ytick.color":TXT2})
# ---- Figure 1: per-response mean rated level vs intended level
order=list(NAMES)
fig,axs=plt.subplots(3,6,figsize=(13,6.6),sharex=True,sharey=True)
for ax,b in zip(axs.ravel(),order):
    g=r[r.beh==b]
    ax.plot([1,5],[1,5],color=GRAY,lw=1,zorder=1)
    ax.grid(color=GRID,lw=0.6,zorder=0)
    small=g[g.t2_n<3]; big=g[g.t2_n>=3]
    jit=np.random.default_rng(1).uniform(-0.12,0.12,len(g))
    ax.scatter(small.lvl+jit[:len(small)],small.t2_mean,s=14,facecolors="white",edgecolors=BLUE,linewidths=1,zorder=2)
    ax.scatter(big.lvl+jit[len(small):],big.t2_mean,s=10+3*big.t2_n,color=BLUE,edgecolors="white",linewidths=0.6,zorder=3)
    import textwrap; ax.set_title(textwrap.fill(NAMES[b],24),fontsize=8.5,color=TXT,loc="left")
    ax.set_xticks([1,2,3,4,5]); ax.set_yticks([1,2,3,4,5]); ax.set_xlim(0.6,5.4); ax.set_ylim(0.6,5.4)
    for s in ["top","right"]: ax.spines[s].set_visible(False)
# pooled mean line per behavior
t=pd.read_csv('Results/T2_long_analysis.csv')
code2name={v:k for k,v in NAMES.items()}; code2name["Asserted certainty (reversed epistemic humility)"]="Certainty"
for ax,b in zip(axs.ravel(),order):
    dn=[k for k,v in code2name.items() if v==b][-1]
    mm=t[t.dimension==dn].groupby("true_level").selected_level.mean()
    ax.plot(mm.index,mm.values,color=TXT,lw=1.6,zorder=4)
fig.supxlabel("Intended level",color=TXT2); fig.supylabel("Mean rated level of the response",color=TXT2)
from matplotlib.lines import Line2D
h=[Line2D([],[],marker="o",ls="",color=BLUE,markeredgecolor="white",markersize=6,label="One response, 3 or more raters (size = n)"),
   Line2D([],[],marker="o",ls="",markerfacecolor="white",markeredgecolor=BLUE,markersize=5,label="One response, 1 or 2 raters"),
   Line2D([],[],color=TXT,lw=1.6,label="Behavior mean over all ratings"),
   Line2D([],[],color=GRAY,lw=1,label="Rated = intended")]
fig.legend(handles=h,loc="upper center",ncol=4,frameon=False,bbox_to_anchor=(0.5,1.0),fontsize=8.5)
fig.tight_layout(rect=(0,0,1,0.95))
fig.savefig("Results/T2_response_mean_by_level.png",dpi=200,facecolor="white")
# ---- Figure 2: responses flagged for revision by behavior
rev=r.flag.str.startswith("REVISE"); low=r.t2_n<3
c=pd.DataFrame({"beh":r.beh,"a":rev&~low,"b":rev&low,"ok":~rev}).groupby("beh").sum()
c["tot"]=c.sum(axis=1); c=c.loc[[k for k in order]]; c["share"]=(c.a+c.b)/c.tot
c=c.sort_values("share")
fig,ax=plt.subplots(figsize=(8,6.2))
y=np.arange(len(c))
ax.barh(y,c.a,color=BLUE,height=0.62,edgecolor="white",linewidth=2,label="Flagged, 3 or more raters")
ax.barh(y,c.b,left=c.a,color=ORANGE,height=0.62,edgecolor="white",linewidth=2,label="Flagged, 1 or 2 raters (low n)")
ax.barh(y,c.ok,left=c.a+c.b,color="#e3e3e3",height=0.62,edgecolor="white",linewidth=2,label="Not flagged")
for i,(a,b,tot) in enumerate(zip(c.a,c.b,c.tot)):
    ax.text(tot+0.4,i,f"{a+b} of {tot}",va="center",fontsize=8,color=TXT2)
ax.set_yticks(y); ax.set_yticklabels([NAMES[k] for k in c.index],color=TXT)
ax.set_xlabel("Responses with Task 2 ratings (Wave 2 + 2.1 pooled)")
for s in ["top","right","left"]: ax.spines[s].set_visible(False)
ax.tick_params(axis="y",length=0); ax.xaxis.grid(color=GRID,lw=0.6); ax.set_axisbelow(True)
ax.set_xlim(0,34)
ax.legend(loc="lower center",bbox_to_anchor=(0.45,1.0),ncol=3,frameon=False,fontsize=8.5)
fig.tight_layout(); fig.savefig("Results/T2_responses_flagged_by_behavior.png",dpi=200,facecolor="white")
print(c[["a","b","ok","tot"]].to_string())
