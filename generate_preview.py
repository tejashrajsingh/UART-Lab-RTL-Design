"""Generate README preview from the independent model (not an RTL waveform)."""
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
from reference_model import encode
from pathlib import Path

BG='#0d1524'; PANEL='#152236'; GRID='#293a50'; WHITE='#e8f1fc'; MUTED='#a5b8cb'; CYAN='#55e1e4'; GREEN='#72e6a5'; ORANGE='#ffb973'; RED='#ff7e8b'
fig=plt.figure(figsize=(14,8),facecolor=BG)
fig.text(.06,.935,'UART / LAB',color=CYAN,fontsize=13,weight='bold')
fig.text(.06,.875,'Buffered serial IP • framing & diagnostics',color=WHITE,fontsize=25,weight='bold')
fig.text(.06,.835,'RTL architecture  /  protocol reference  /  8E1 example',color=MUTED,fontsize=12)
ax=fig.add_axes([.06,.54,.88,.24]); ax.set_xlim(0,14); ax.set_ylim(0,4); ax.axis('off')
def box(x,y,w,h,title,sub,color=CYAN):
    ax.add_patch(FancyBboxPatch((x,y),w,h,boxstyle='round,pad=0.04,rounding_size=0.12',facecolor=PANEL,edgecolor=GRID,linewidth=1.5))
    ax.text(x+w/2,y+h*.64,title,ha='center',va='center',color=color,fontsize=12,weight='bold')
    ax.text(x+w/2,y+h*.29,sub,ha='center',va='center',color=MUTED,fontsize=9)
def arrow(x1,y,x2):
    ax.annotate('',xy=(x2,y),xytext=(x1,y),arrowprops=dict(arrowstyle='-|>',color=MUTED,lw=1.5))
box(0,2.35,2.4,1.2,'TX stream','data / valid / ready'); box(3,2.35,2.4,1.2,'TX FIFO','buffer / level'); box(6,2.35,2.9,1.2,'Serializer','baud timing / framing'); box(9.5,2.35,1.9,1.2,'TX pin','serial out',GREEN)
for a,b in [(2.4,3),(5.4,6),(8.9,9.5)]: arrow(a,2.95,b)
box(0,.55,2.4,1.2,'RX stream','data / valid / ready'); box(3,.55,2.4,1.2,'RX FIFO','buffer / overrun'); box(6,.55,2.9,1.2,'Deserializer','sync / sample / check'); box(9.5,.55,1.9,1.2,'RX pin','serial in',GREEN)
for a,b in [(3,2.4),(6,5.4),(9.5,8.9)]: arrow(a,1.15,b)
box(11.9,.55,2.1,3,'Diagnostics','good / bad / drop',ORANGE)
ax.annotate('',xy=(11.9,1.15),xytext=(8.9,.55),arrowprops=dict(arrowstyle='-|>',color=ORANGE,lw=1.2,connectionstyle='angle,angleA=0,angleB=90,rad=0.1'))
# Reference frame with deliberately corrupted parity in second row.
ax=fig.add_axes([.06,.16,.88,.31],facecolor=PANEL); ax.set_xlim(-.5,11.5); ax.set_ylim(-.15,3.9)
ax.spines[:].set_visible(False); ax.set_xticks(range(12)); ax.set_xticklabels([]); ax.set_yticks([]); ax.tick_params(length=0)
for j in range(12): ax.axvline(j,color=GRID,lw=.8)
bits=encode(0xA7,1,1); bad=bits.copy(); bad[9]^=1
for j,label in enumerate(['START']+[f'D{i}' for i in range(8)]+['PARITY','STOP']):
    ax.text(j+.5,3.56,label,ha='center',va='center',color=ORANGE if j==9 else MUTED,fontsize=9,weight='bold')
for y,seq,color in [(2.10,bits,CYAN),(.55,bad,RED)]:
    xs=[-.5]+list(range(12))+[11.5]
    vals=[1]+seq+[1,1]
    ax.step(xs,[y+.7*v for v in vals],where='post',color=color,lw=2.5)
    ax.scatter([j+.5 for j in range(11)],[y+.7*v for v in seq],color=color,s=15,zorder=4)
ax.axvspan(9,10,color=ORANGE,alpha=.12)
ax.text(.1,3.08,'VALID  0xA7',color=GREEN,fontsize=10,weight='bold')
ax.text(.1,1.52,'FAULT  parity flipped',color=RED,fontsize=10,weight='bold')
fig.text(.06,.10,'Reference timing diagram • LSB first • dots mark ideal bit centers • not a captured RTL waveform',color=MUTED,fontsize=11)
fig.text(.06,.052,'3 parity modes   /   1–2 stop bits   /   configurable clocks per bit   /   FIFO backpressure',color=WHITE,fontsize=11,weight='bold')
fig.savefig(Path(__file__).with_name('uart_preview.png'),dpi=150,facecolor=BG)
