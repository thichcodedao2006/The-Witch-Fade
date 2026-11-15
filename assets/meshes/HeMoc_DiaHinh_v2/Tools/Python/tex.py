"""Texture pixel-art 128×128 cho địa hình Hệ Mộc (liền mạch khi lát)."""
import numpy as np, random, math
from PIL import Image
N=128
def H(h): h=h.lstrip('#'); return np.array([int(h[i:i+2],16) for i in (0,2,4)],np.uint8)
# Bảng màu: Thực vật (cỏ), Đất đá Hệ Mộc + gỗ/đá làng
# ---- Bảng màu v3: lấy từ ảnh tham khảo (xanh xám dịu, cát kem, đá xám ấm) ----
PAL={   # v4: lấy từ ảnh tham khảo đường lát gạch (cỏ ô liu ấm, gạch nâu be, bóng xám nâu)
 'G0':'#2E301A','G1':'#4E532D','G2':'#656B22','G3':'#7E852E','G4':'#889843','G5':'#9FA64B','G6':'#C2C46E',   # cỏ
 'S0':'#876547','S1':'#A48261','S2':'#C9A47C','S3':'#DDBB95','S4':'#EED6B0',                                # cát / lối đất
 'D0':'#3A2A1F','D1':'#533F30','D2':'#735133',                                                              # đất sẫm
 'K0':'#7A583A','K1':'#987656','K2':'#B2916F','K3':'#BF9E7C',                                               # gạch
 'R0':'#3E3732','R1':'#584942','R2':'#6C5F58','R3':'#8A7D72','R4':'#A99C8E','R5':'#C9BFB2',                 # đá xám nâu
 'F0':'#C9523A','F1':'#E89A7A',                                                                             # hoa
}
C={k:H(v) for k,v in PAL.items()}
PALETTE=np.array(list(C.values()))
def mix(a,b,t): return (a.astype(float)*(1-t)+b.astype(float)*t).astype(np.uint8)
GR=[C['G0'],C['G1'],C['G2'],C['G3'],C['G4'],mix(C['G4'],C['G5'],.5),C['G5'],C['G6']]
KG=[C['D1'],C['K0'],C['K1'],C['S1'],C['K2'],C['K3'],C['S3'],C['S4']]   # gạch: tối→sáng
DI=[C['D0'],C['D1'],mix(C['D1'],C['D2'],.6),C['D2'],mix(C['D2'],C['S0'],.5),C['S0'],mix(C['S0'],C['S1'],.6),C['S1']]   # đất nâu
SA=[C['D2'],C['S0'],C['S1'],mix(C['S1'],C['S2'],.5),C['S2'],mix(C['S2'],C['S3'],.5),C['S3'],C['S4']]                   # cát
ST=[C['R0'],C['R1'],mix(C['R1'],C['R2'],.5),C['R2'],mix(C['R2'],C['R3'],.5),C['R3'],C['R4'],C['R5']]
FL=[C['S4'],C['S3'],C['F1'],C['R5'],C['F0']]
def noise(seed,cell,octs=3):
    """value noise liền mạch (wrap) kích thước N×N, 0..1"""
    rng=np.random.default_rng(seed); out=np.zeros((N,N)); amp=1; tot=0
    for o in range(octs):
        c=max(2,cell//(2**o)); c=2**int(round(math.log2(c))); g=rng.random((N//c+1,N//c+1)); g[-1,:]=g[0,:]; g[:,-1]=g[:,0]
        y,x=np.mgrid[0:N,0:N]/c; x0=x.astype(int); y0=y.astype(int); fx=x-x0; fy=y-y0
        fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
        v=(g[y0,x0]*(1-fx)+g[y0,x0+1]*fx)*(1-fy)+(g[y0+1,x0]*(1-fx)+g[y0+1,x0+1]*fx)*fy
        out+=v*amp; tot+=amp; amp*=0.5
    return out/tot
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16.0
def tones(v,levels,dither=0.12):
    d=(BAYER[np.arange(N)[:,None]%4,np.arange(N)[None,:]%4]-0.5)*dither
    return np.clip(((v+d)*levels).astype(int),0,levels-1)
def put(img,x,y,c):
    img[y%N,x%N]=c
def wrap_ok(x,y,m=0): return True

# ---------------- CỎ ----------------
def grass(seed,flowers=0,tufts=70,clover=False,dark=False):
    rng=random.Random(seed)
    v=noise(seed,32)*0.6+noise(seed+7,8,2)*0.4
    t=tones(v,5,0.16)
    pal=[GR[1],GR[2],GR[2],GR[3],GR[4]] if dark else [GR[3],GR[3],GR[4],GR[4],GR[5]]
    img=np.zeros((N,N,3),np.uint8)
    for i,c in enumerate(pal): img[t==i]=c
    hi=GR[4] if dark else GR[6]; mid=GR[3] if dark else GR[4]; sh=GR[0] if dark else GR[1]
    for _ in range(22):   # cụm lá tối (vết bóng) dạng múi
        x,y=rng.randrange(N),rng.randrange(N); r=rng.choice([2,3,3,4])
        for dy in range(-r,r+1):
            for dx in range(-r-1,r+2):
                if dx*dx/(r+1)**2+dy*dy/r**2<=1 and rng.random()<0.85: put(img,x+dx,y+dy,GR[2] if not dark else GR[1])
        for dx in range(-r,r+1): put(img,x+dx,y-r-1,mid)
    for _ in range(tufts):   # búi lá: 3 lá cong + bóng chân
        x,y=rng.randrange(N),rng.randrange(N)
        for lx,h,lean in ((-2,3,-1),(0,5,0),(2,4,1)):
            for k in range(h):
                xx=x+lx+(lean if k>=h-2 else 0)
                put(img,xx,y-k,hi if k>=h-2 else mid)
        for dx in range(-3,4): put(img,x+dx,y+1,sh)
    if clover:
        for _ in range(16):
            x,y=rng.randrange(N),rng.randrange(N)
            for dx,dy in ((0,-1),(-1,0),(1,0),(0,1)): put(img,x+dx,y+dy,hi)
            put(img,x,y,mid); put(img,x-1,y+1,sh); put(img,x+1,y+1,sh); put(img,x,y+2,sh)
    for _ in range(flowers):
        x,y=rng.randrange(N),rng.randrange(N); c=FL[rng.randrange(4)]
        for dx,dy in ((0,-1),(-1,0),(1,0),(0,1)): put(img,x+dx,y+dy,c)
        put(img,x,y,FL[4]); put(img,x-1,y+2,sh); put(img,x,y+2,sh); put(img,x+1,y+2,sh)
        put(img,x+2,y+1,mid); put(img,x+3,y,hi)
    return img

# ---------------- ĐẤT ----------------
def dirt(seed,pebbles=26,sandy=False):
    rng=random.Random(seed)
    v=noise(seed,24)*0.6+noise(seed+3,6,2)*0.4
    t=tones(v,4); pal=[SA[5],SA[6],SA[6],SA[6]] if sandy else [DI[2],DI[3],DI[4],DI[5]]
    pk=SA if sandy else DI
    img=np.zeros((N,N,3),np.uint8)
    for i,c in enumerate(pal): img[t==i]=c
    for _ in range(pebbles):
        x,y=rng.randrange(N),rng.randrange(N); w=rng.choice([2,3,4]); h=rng.choice([2,3])
        for dy in range(h):
            for dx in range(w): put(img,x+dx,y+dy,pk[6] if not sandy else pk[3])
        for dx in range(w): put(img,x+dx,y-1,pk[7]); put(img,x+dx,y+h,pk[1] if not sandy else pk[2])
        put(img,x+w,y+h-1,pk[1] if not sandy else pk[2])
    for _ in range(6 if not sandy else 3):   # vết nứt nhỏ
        x,y=rng.randrange(N),rng.randrange(N)
        for k in range(rng.randrange(5,11)):
            put(img,x,y,pk[1] if not sandy else pk[2]); x+=rng.choice([1,1,0]); y+=rng.choice([-1,0,1])
    return img
def tilled(seed):
    img=dirt(seed,pebbles=8); rng=random.Random(seed)
    for r in range(4):
        y0=r*32
        for y in range(32):
            yy=y0+y
            if y<4: img[yy]=np.where(np.random.default_rng(seed+yy).random((N,1))<.3,DI[5],DI[6])
            elif y<20: pass
            elif y<23: img[yy]=DI[2]
            elif y<28: img[yy]=DI[1]
            else: img[yy]=DI[2]
    for x in range(0,N,2):
        for r in range(4):
            if rng.random()<.25: put(img,x,r*32+21,DI[0])
    return img

# ---------------- ĐÁ ----------------
def cobble(seed,stones=26,moss=True,light=False):
    from scipy import ndimage
    rng=np.random.default_rng(seed)
    # điểm phân bố đều (jitter lưới) để viên đá đều cỡ
    g=int(round(stones**0.5)); pts=[]
    for i in range(g):
        for j in range(g): pts.append(((i+0.5+rng.uniform(-.35,.35))*N/g,(j+0.5+rng.uniform(-.35,.35))*N/g))
    pts=np.array(pts); K=len(pts)
    y,x=np.mgrid[0:N,0:N]
    d1=np.full((N,N),1e9); d2=np.full((N,N),1e9); idx=np.zeros((N,N),int)
    for i,(px,py) in enumerate(pts):
        for ox in (-N,0,N):
            for oy in (-N,0,N):
                d=np.hypot(x-px-ox,y-py-oy)
                m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); idx=np.where(m,i,idx); d1=np.where(m,d,d1)
    edge=(d2-d1)/2.0     # khoảng cách tới mạch
    # bo tròn: dùng khoảng cách tới mạch + đóng mở hình thái (lặp lại có wrap)
    stone=edge>2.2
    big=np.tile(stone,(3,3)); disk=np.hypot(*np.mgrid[-3:4,-3:4])<=3
    big=ndimage.binary_opening(big,structure=disk); stone=big[N:2*N,N:2*N]
    inside=np.tile(stone,(3,3)); dist=ndimage.distance_transform_edt(inside)[N:2*N,N:2*N]
    base=dirt(seed+40,pebbles=0)
    img=base.copy(); img=(img*0.7).astype(np.uint8)
    tone=[ST[3],ST[4],ST[3],ST[2],ST[4]] if not light else [ST[6],ST[7],ST[6],ST[5],ST[6]]
    hi=ST[6] if not light else C['S4']; sh=ST[1] if not light else ST[3]
    col=np.array([tone[i%5] for i in range(K)])
    img[stone]=col[idx][stone]
    n=noise(seed+11,8,2)
    img[stone&(n>0.66)&(dist>3)]=(ST[5] if not light else ST[7])
    # ánh sáng trên-trái / bóng dưới-phải theo từng viên
    def sh_(a,dy,dx): return np.roll(np.roll(a,dy,0),dx,1)
    rim_hi=stone&~sh_(stone,1,0)|stone&~sh_(stone,0,1)
    rim_sh=stone&~sh_(stone,-1,0)|stone&~sh_(stone,0,-1)
    img[rim_hi&(dist<=2)]=hi
    img[rim_sh&(dist<=2)]=sh
    out=~stone; img[out&sh_(stone,1,1)]=ST[0]   # bóng đổ dưới viên đá
    img[out&~sh_(stone,1,1)]=ST[1]
    if moss:
        mm=noise(seed+5,16,2)
        img[out&(mm>0.6)]=GR[2]; img[out&(mm>0.72)]=GR[3]
    return img
def slab(seed):
    rng=random.Random(seed)
    v=noise(seed,20)*0.6+noise(seed+2,6,2)*0.4
    t=tones(v,3); pal=[ST[3],ST[4],ST[5]]
    img=np.zeros((N,N,3),np.uint8)
    for i,c in enumerate(pal): img[t==i]=c
    for k in range(0,N,64):            # mạch ghép 2×2 phiến
        img[k:k+2,:]=ST[1]; img[:,k:k+2]=ST[1]; img[(k+2)%N,:]=ST[7]; img[:,(k+2)%N]=ST[7]
    for _ in range(5):
        x,y=rng.randrange(N),rng.randrange(N)
        for _ in range(rng.randrange(6,14)): put(img,x,y,ST[2]); x+=rng.choice([1,1,0,-1]); y+=rng.choice([1,0])
    mm=noise(seed+9,16,2); img[(mm>0.8)]=GR[2]; img[(mm>0.86)]=GR[3]
    return img

# ---------------- CHUYỂN TIẾP BO CONG ----------------
EDGE=44; R=44   # cỏ phủ 44 px từ mép; bán kính bo góc 44 px (góc trong là 1/4 hình tròn tròn đều)
def _raw_mask(kind):
    y,x=np.mgrid[0:N,0:N]+0.5
    if kind=='edge': return y<EDGE
    if kind=='corner_out':
        g=(y<EDGE)|(x<EDGE); cx=cy=EDGE+R; inq=(x<cx)&(y<cy)
        return g|(inq&(np.hypot(x-cx,y-cy)>R))
    if kind=='corner_in':
        cx=cy=EDGE-R; g=(x<EDGE)&(y<EDGE)
        return g&~((x>cx)&(y>cy)&(np.hypot(x-cx,y-cy)>R))
    if kind=='strip': return (y<EDGE)|(y>=N-EDGE)
    if kind=='end':
        g=(y<EDGE)|(y>=N-EDGE)|(x<EDGE); cx=EDGE+R
        c1=(x<cx)&(y<EDGE+R)&(np.hypot(x-cx,y-(EDGE+R))>R); c2=(x<cx)&(y>N-EDGE-R)&(np.hypot(x-cx,y-(N-EDGE-R))>R)
        return g|c1|c2
    if kind=='island':   # 1 ô lối đi lẻ: cỏ bao quanh, lối đi tròn ở giữa
        return np.hypot(x-N/2,y-N/2)>N/2-EDGE+8
    raise ValueError(kind)
def mask_grass(kind,amp=2.2,period=16,rot=0):
    from scipy import ndimage
    m=np.rot90(_raw_mask(kind),-rot)   # rot: số lần quay 90° theo chiều kim đồng hồ
    s=ndimage.distance_transform_edt(m)-ndimage.distance_transform_edt(~m)
    y,x=np.mgrid[0:N,0:N]
    bump=amp*(np.sqrt(np.abs(np.sin(np.pi*(x+y)/period)))*2-1.3)   # múi tròn
    return (s+bump)>0
def blend(grass_img,path_img,gm,seed,shadow=DI[1],path_dark=None,edge=None,lip=None,tuft=None):
    """ghép cỏ lên lối đi: viền cỏ đậm, bóng đổ xuống lối đi, búi cỏ thò ra mép"""
    img=path_img.copy(); img[gm]=grass_img[gm]
    gm_i=gm.astype(int)
    def sh(a,dy,dx):
        p=np.pad(a,1,mode='edge'); return p[1-dy:1-dy+N,1-dx:1-dx+N]
    # viền: pixel cỏ kề lối đi
    border=gm&((sh(gm_i,1,0)==0)|(sh(gm_i,-1,0)==0)|(sh(gm_i,0,1)==0)|(sh(gm_i,0,-1)==0))
    img[border]=GR[1] if edge is None else edge
    inner=gm&~border&((sh(border.astype(int),1,0)==1)|(sh(border.astype(int),-1,0)==1)|(sh(border.astype(int),0,1)==1)|(sh(border.astype(int),0,-1)==1))
    img[inner]=GR[5] if lip is None else lip
    # bóng trên lối đi (2 px quanh mép cỏ)
    near=~gm&((sh(gm_i,1,0)==1)|(sh(gm_i,0,1)==1)|(sh(gm_i,-1,0)==1)|(sh(gm_i,0,-1)==1))
    near2=~gm&~near&((sh(near.astype(int),1,0)==1)|(sh(near.astype(int),0,1)==1))
    pd=path_dark if path_dark is not None else shadow
    img[near]=pd
    img[near2]=(img[near2].astype(int)*0.75+pd.astype(int)*0.25).astype(np.uint8)
    # búi cỏ thò ra lối đi, tránh sát mép ô 6px để liền mạch
    rng=random.Random(seed)
    ys,xs=np.where(border)
    for _ in range(len(xs)//9):
        i=rng.randrange(len(xs)); x,y=xs[i],ys[i]
        if min(x,y,N-1-x,N-1-y)<6: continue
        # hướng ra ngoài vùng cỏ
        dx=1 if x+1<N and not gm[y,x+1] else (-1 if x-1>=0 and not gm[y,x-1] else 0)
        dy=1 if y+1<N and not gm[y+1,x] else (-1 if y-1>=0 and not gm[y-1,x] else 0)
        L=rng.choice([2,3,3,4])
        tc=tuft or (GR[5],GR[6],GR[1])
        for k in range(1,L+1): put(img,x+dx*k,y+dy*k,tc[0] if k<L else tc[1])
        put(img,x+dx*(L+1)+dy,y+dy*(L+1)+dx,tc[2])
    return img

# ---------------- MẶT VÁCH (khối nổi) ----------------
def cliff_side(seed):
    """mặt đứng của khối cỏ nổi: viền cỏ rủ xuống ở trên, đất/đá nhiều lớp, rễ cây"""
    rng=random.Random(seed)
    v=noise(seed,16)*0.5+noise(seed+4,6,2)*0.5
    img=np.zeros((N,N,3),np.uint8)
    yy=np.arange(N)[:,None]*np.ones((1,N))
    xx=np.ones((N,1))*np.arange(N)[None,:]
    band=(((yy+3*np.sin(2*np.pi*xx/N*2))/22).astype(int)%2)
    t=tones(v*0.8+band*0.15,4)
    pal=[DI[1],DI[2],DI[3],DI[4]]
    for i,c in enumerate(pal): img[t==i]=c
    img[(((yy+3*np.sin(2*np.pi*xx/N*2)).astype(int))%22==0)&(noise(seed+8,16,2)>0.4)]=DI[1]
    for _ in range(9):   # đá lộ trong vách
        x,y=rng.randrange(N),rng.randrange(24,N-8); w=rng.randrange(6,13); h=rng.randrange(4,8)
        for dy in range(h):
            for dx in range(w):
                if (dx in (0,w-1)) and (dy in (0,h-1)): continue
                put(img,x+dx,y+dy,ST[4] if dy>0 else ST[6])
        for dx in range(1,w-1): put(img,x+dx,y+h,ST[1])
    for _ in range(5):   # rễ cây
        x=rng.randrange(N); y=rng.randrange(14,40)
        for k in range(rng.randrange(10,24)): put(img,x,y+k,DI[6] if k%3 else DI[5]); x+=rng.choice([0,0,1,-1])
    # mép cỏ trên cùng rủ xuống (liền mạch theo chiều ngang)
    lip=np.array([10+int(3*math.sin(2*math.pi*x/N*3)+2*math.sin(2*math.pi*x/N*7+1)) for x in range(N)])
    for x in range(N):
        L=lip[x]
        for yv in range(L): img[yv,x]=GR[4] if yv<3 else (GR[3] if yv<L-2 else GR[2])
        img[L-1,x]=GR[1]; img[L,x]=DI[0]; img[min(L+1,N-1),x]=DI[1]
        if x%5==rng.randrange(5): 
            for k in range(rng.randrange(2,6)): put(img,x,L+k,GR[3] if k<2 else GR[1])
    img[0:2,:]=GR[6]
    img[-3:,:]=DI[0]   # chân vách tối
    return img

def save(img,path): Image.fromarray(img).save(path)

# ---------------- BỘ 47 Ô (blob) ----------------
SIDES=['N','E','S','W']
def _edge_raw(side):
    y,x=np.mgrid[0:N,0:N]+0.5
    return {'N':y<EDGE,'S':y>=N-EDGE,'W':x<EDGE,'E':x>=N-EDGE}[side]
def _corner_out_raw(cn):   # cỏ ở 2 cạnh kề, góc lối đi bo tròn
    rot={'NW':0,'NE':1,'SE':2,'SW':3}[cn]; return np.rot90(_raw_mask('corner_out'),-rot)
def _corner_in_raw(cn):    # cỏ chỉ ở góc
    rot={'NW':0,'NE':1,'SE':2,'SW':3}[cn]; return np.rot90(_raw_mask('corner_in'),-rot)
def blob_configs():
    """Trả về danh sách (cạnh cỏ, góc lõm) hợp lệ – đúng 47 trường hợp"""
    out=[]
    for m in range(16):
        g=[SIDES[i] for i in range(4) if m>>i&1]
        cands=[cn for cn in ['NW','NE','SE','SW'] if cn[0] not in g and cn[1] not in g]
        for cm in range(1<<len(cands)):
            out.append((g,[cands[i] for i in range(len(cands)) if cm>>i&1]))
    return out
def blob_mask(g,lom,amp=2.2,period=16):
    from scipy import ndimage
    y,x=np.mgrid[0:N,0:N]+0.5; rr=(N-2*EDGE)/2
    if len(g)>=3:   # đầu cụt / ô lẻ: lối đi kết thúc bằng nửa hình tròn
        path=np.hypot(x-N/2,y-N/2)<=rr
        if len(g)==3:
            o=[d for d in SIDES if d not in g][0]
            band=(np.abs(y-N/2)<=rr) if o in 'EW' else (np.abs(x-N/2)<=rr)
            half={'E':x>=N/2,'W':x<=N/2,'N':y<=N/2,'S':y>=N/2}[o]
            path|=band&half
        m=~path
    else:
        m=np.zeros((N,N),bool)
    for s in g: m|=_edge_raw(s)
    if len(g)<3:
        for cn in ['NW','NE','SE','SW']:
            if cn[0] in g and cn[1] in g: m|=_corner_out_raw(cn)
    for cn in lom: m|=_corner_in_raw(cn)
    if not m.any(): return m
    s=ndimage.distance_transform_edt(m)-ndimage.distance_transform_edt(~m)
    y,x=np.mgrid[0:N,0:N]
    bump=amp*(np.sqrt(np.abs(np.sin(np.pi*(x+y)/period)))*2-1.3)
    return (s+bump)>0
def blob_name(pre,g,lom):
    return f"{pre}_{''.join(g) if g else 'O'}" + (f"_L{'-'.join(lom)}" if lom else '')


# ---------------- LƯỢNG TỬ HOÁ VỀ 8 MÀU ----------------
def quantize(img):
    """Mỗi pixel → 1 trong 8 màu bảng Hệ Mộc. Chọn cặp màu (a,b) mà đoạn a–b đi gần pixel nhất,
    rồi dither có trật tự (Bayer 4×4) theo tỉ lệ pha → sắc trung gian luôn là xen kẽ đúng 2 màu tạo ra nó."""
    f=img.astype(float).reshape(-1,3); pal=PALETTE.astype(float); K=len(pal)
    best=np.full(len(f),1e18); bi=np.zeros(len(f),int); bj=np.zeros(len(f),int); bt=np.zeros(len(f))
    for i in range(K):
        for j in range(K):
            a=pal[i]; ab=pal[j]-a; L=(ab**2).sum()
            t=np.zeros(len(f)) if L==0 else np.clip(((f-a)*ab).sum(1)/L,0,0.5)   # t≤0.5: i là màu chính
            d=((f-(a+ab*t[:,None]))**2).sum(1)
            m=d<best-1e-6; best[m]=d[m]; bi[m]=i; bj[m]=j; bt[m]=t[m]
    yy,xx=np.divmod(np.arange(N*N),N); thr=BAYER[yy%4,xx%4]
    pick=np.where(bt>thr+1/32,bj,bi)
    return PALETTE[pick].reshape(N,N,3).astype(np.uint8)


# ---------------- CỎ TỐI ----------------
def grass_dark(seed,tufts=60,flowers=0):
    """cỏ tối (dưới tán cây, vùng ẩm, ốc đảo): G1–G2, búi lá G3"""
    rng=random.Random(seed)
    v=noise(seed,32)*0.6+noise(seed+7,8,2)*0.4
    t=tones(v,4,0.16); pal=[GR[1],GR[1],GR[2],GR[2]]
    img=np.zeros((N,N,3),np.uint8)
    for i,c in enumerate(pal): img[t==i]=c
    for _ in range(18):
        x,y=rng.randrange(N),rng.randrange(N); r=rng.choice([2,3,4])
        for dy in range(-r,r+1):
            for dx in range(-r-1,r+2):
                if dx*dx/(r+1)**2+dy*dy/r**2<=1 and rng.random()<0.85: put(img,x+dx,y+dy,GR[0])
        for dx in range(-r,r+1): put(img,x+dx,y-r-1,GR[2])
    for _ in range(tufts):
        x,y=rng.randrange(N),rng.randrange(N)
        for lx,h,lean in ((-2,3,-1),(0,5,0),(2,4,1)):
            for k in range(h): put(img,x+lx+(lean if k>=h-2 else 0),y-k,GR[3] if k>=h-2 else GR[2])
        for dx in range(-3,4): put(img,x+dx,y+1,GR[0])
    for _ in range(flowers):
        x,y=rng.randrange(N),rng.randrange(N); c=[C['F1'],C['R5'],C['S3']][rng.randrange(3)]
        for dx,dy in ((0,-1),(-1,0),(1,0),(0,1)): put(img,x+dx,y+dy,c)
        put(img,x,y,C['S2']); put(img,x,y+2,GR[0])
    return img

# ---------------- CÁT SA MẠC ----------------
def sand(seed,kind='plain'):
    """kind: plain | ripple (gợn sóng gió) | pebble (sỏi) | cracked (đất nứt khô) | dark (cát ẩm/tối)"""
    rng=random.Random(seed)
    v=noise(seed,32)*0.6+noise(seed+3,8,2)*0.4
    if kind=='dark': pal=[SA[2],SA[3],SA[3],SA[4]]
    else: pal=[SA[4],SA[5],SA[6],SA[6]]
    t=tones(v,4); img=np.zeros((N,N,3),np.uint8)
    for i,c in enumerate(pal): img[t==i]=c
    y,x=np.mgrid[0:N,0:N]
    if kind=='ripple':   # gợn cát: sóng cong liền mạch, sáng phía trên, bóng phía dưới
        w=(y+6*np.sin(2*np.pi*x/N*2)+3*np.sin(2*np.pi*x/N*5+1))%16
        img[(w>=0)&(w<1.0)]=SA[7]; img[(w>=9.5)&(w<11.0)]=SA[5]; img[(w>=11.0)&(w<11.8)]=SA[4]   # gợn nhẹ, cùng tông nền
    if kind=='pebble':
        for _ in range(40):
            px,py=rng.randrange(N),rng.randrange(N); w_=rng.choice([2,3,4]); h_=rng.choice([2,3])
            col=[ST[4],ST[5],C['S0']][rng.randrange(3)]
            for dy in range(h_):
                for dx in range(w_): put(img,px+dx,py+dy,col)
            for dx in range(w_): put(img,px+dx,py-1,ST[6] if col is not C['S0'] else SA[4]); put(img,px+dx,py+h_,SA[2])
    if kind=='cracked':   # mảng đất khô nứt: nhiều mảng nhỏ, vết nứt mảnh, mép mảng hơi cong lên
        rngn=np.random.default_rng(seed); g=6; pts=[]
        for i in range(g):
            for j in range(g): pts.append(((i+0.5+rngn.uniform(-.35,.35))*N/g,(j+0.5+rngn.uniform(-.35,.35))*N/g))
        d1=np.full((N,N),1e9); d2=np.full((N,N),1e9)
        for px,py in pts:
            for ox in (-N,0,N):
                for oy in (-N,0,N):
                    d=np.hypot(x-px-ox,y-py-oy); m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); d1=np.where(m,d,d1)
        e=(d2-d1)/2
        img[e<2.5]=SA[5]; img[e<1.3]=SA[2]; img[e<0.6]=SA[1]
    if kind in ('plain','dark'):
        for _ in range(16):
            px,py=rng.randrange(N),rng.randrange(N); put(img,px,py,SA[2]); put(img,px+1,py,SA[3]); put(img,px,py-1,SA[7])
    return img

def sandstone_side(seed):
    """mặt vách đồi đá cát (sa mạc): các lớp đá cát ngang, viền cát trên đỉnh"""
    rng=random.Random(seed)
    yy=np.arange(N)[:,None]*np.ones((1,N)); xx=np.ones((N,1))*np.arange(N)[None,:]
    v=noise(seed,16)*0.5+noise(seed+4,8,2)*0.5
    band=(((yy+2*np.sin(2*np.pi*xx/N*2))/18).astype(int)%3)
    pal3=[[SA[2],SA[3]],[SA[1],SA[2]],[SA[3],SA[4]]]
    img=np.zeros((N,N,3),np.uint8)
    for b in range(3):
        for k in range(2): img[(band==b)&((v>0.5)==bool(k))]=pal3[b][k]
    line=(((yy+2*np.sin(2*np.pi*xx/N*2)).astype(int))%18==0)
    img[line]=SA[0]
    img[np.roll(line,1,0)]=SA[5]
    for _ in range(7):   # hốc đá
        x,y=rng.randrange(N),rng.randrange(20,N-10); w=rng.randrange(4,10); h=rng.randrange(3,6)
        for dy in range(h):
            for dx in range(w):
                if (dx in (0,w-1)) and (dy in (0,h-1)): continue
                put(img,x+dx,y+dy,C['D2'] if dy<h-1 else C['D1'])
    lip=np.array([7+int(2*math.sin(2*math.pi*x/N*3)+1.5*math.sin(2*math.pi*x/N*7+1)) for x in range(N)])
    for x in range(N):
        L=lip[x]
        for yv in range(L): img[yv,x]=SA[6] if yv<L-2 else SA[4]
        img[L,x]=SA[1]
    img[0:2,:]=SA[7]; img[-3:,:]=C['D1']
    return img


# ---------------- ĐƯỜNG LÁT GẠCH (so le) ----------------
def bricks(seed,rows=8,moss=True,worn=True):
    """gạch chữ nhật xếp so le, liền mạch 128×128: mỗi hàng 16 px (mạch 2 px), độ dài viên ngẫu nhiên"""
    rng=random.Random(seed); img=np.zeros((N,N,3),np.uint8); img[:]=KG[1]
    rh=N//rows; mm=noise(seed+3,16,2); wear=noise(seed+5,32,2)
    for r in range(rows):
        y0=r*rh
        # chia hàng thành các viên dài 18–30 px, tổng = 128, lệch nửa viên so với hàng trên
        cuts=[]; x=rng.randrange(6,20) if r%2 else 0
        while True:
            w=rng.choice([18,20,22,24,26])
            if x+w>=N+(cuts[0] if cuts else 0)-12: break
            cuts.append(x); x+=w
        if not cuts: cuts=[0]
        for i,cx in enumerate(cuts):
            nx=cuts[i+1] if i+1<len(cuts) else cuts[0]+N
            w=nx-cx; tone=rng.choice([3,4,4,4,5,5])
            if worn and wear[(y0+rh//2)%N,(cx+w//2)%N]>0.72: tone=min(5,tone+1)
            for yy in range(y0+1,y0+rh-1):
                for xx in range(cx+1,cx+w-1):
                    img[yy%N,xx%N]=KG[tone]
            for xx in range(cx+1,cx+w-1):
                img[(y0+1)%N,xx%N]=KG[min(6,tone+1)]       # mép trên sáng
                img[(y0+rh-2)%N,xx%N]=KG[max(2,tone-1)]    # mép dưới tối
            for yy in range(y0+2,y0+rh-2): img[yy%N,(cx+w-2)%N]=KG[max(2,tone-1)]
            # vân / vết sứt trên mặt gạch
            if rng.random()<0.5:
                px,py=cx+rng.randrange(3,max(4,w-4)),y0+rng.randrange(4,rh-4)
                put(img,px,py,KG[max(2,tone-1)]); put(img,px+1,py,KG[max(2,tone-1)])
            if rng.random()<0.15:
                px,py=cx+rng.randrange(2,max(3,w-3)),y0+rng.randrange(3,rh-3); put(img,px,py,KG[6])
        for xx in range(N): img[y0%N,xx]=KG[0] if rng.random()<0.6 else KG[1]   # mạch ngang
    if moss:   # rêu trong mạch vữa
        dark=(img==KG[0]).all(-1)|(img==KG[1]).all(-1)
        img[dark&(mm>0.66)]=GR[2]; img[dark&(mm>0.74)]=GR[3]
    return img
