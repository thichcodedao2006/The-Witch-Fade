import sys,os,json,shutil,glob
sys.path.insert(0,'/home/claude/terrain')
from tex import *
from PIL import Image
OUT='/home/claude/terrain/out4/Textures'
shutil.rmtree(OUT,ignore_errors=True)
SUB=['Nen','Nen_SaMac','ChuyenTiep_Co_Dat','ChuyenTiep_Co_DuongDa','ChuyenTiep_CoToi_Co','ChuyenTiep_CoToi_Cat','ChuyenTiep_Co_Gach','Vach']
for d in SUB: os.makedirs(f'{OUT}/{d}')
T={}
def sv(img,sub,name): Image.fromarray(quantize(img)).save(f'{OUT}/{sub}/{name}.png'); T[name]=f'{sub}/{name}.png'
G=grass(1); D=dirt(2,sandy=True); CL=cobble(8,light=True); GD=grass_dark(31); SD=sand(41)
base={'Co_01':G,'Co_02_Hoa':grass(4,flowers=9),'Co_03_CoBaLa':grass(9,clover=True),'Co_04_Toi':GD,'Co_05_ToiHoa':grass_dark(33,flowers=7),
      'Dat_01':D,'Dat_02_SoiDa':dirt(12,pebbles=60),'Dat_03_LuongCay':tilled(5),
      'DuongDa_01_CuoiSang':CL,'DuongGach_01':bricks(61),'DuongGach_02_Mon':bricks(62,worn=True,moss=False),'DuongDa_02_CuoiXam':cobble(3),'DaPhien_01':slab(6)}
for k,v in base.items(): sv(v,'Nen',k)
desert={'Cat_01':SD,'Cat_02_GonSong':sand(42,'ripple'),'Cat_03_SoiDa':sand(43,'pebble'),'Cat_04_NutKho':sand(44,'cracked'),'Cat_05_Toi':sand(45,'dark')}
for k,v in desert.items(): sv(v,'Nen_SaMac',k)
seed=500
EDGE_SAND=dict(path_dark=SA[2])
BK=bricks(61)
specs=[('ChuyenTiep_Co_Dat','CoDat',G,D,dict(path_dark=SA[2])),
       ('ChuyenTiep_Co_Gach','CoGach',G,BK,dict(path_dark=KG[0])),
       ('ChuyenTiep_Co_DuongDa','CoDa',G,CL,dict(path_dark=ST[1])),
       ('ChuyenTiep_CoToi_Co','CoToiCo',GD,G,dict(path_dark=GR[2],edge=GR[0],lip=GR[2],tuft=(GR[2],GR[3],GR[0]))),
       ('ChuyenTiep_CoToi_Cat','CoToiCat',GD,SD,dict(path_dark=SA[2],edge=GR[0],lip=GR[2],tuft=(GR[2],GR[3],GR[0])))]
for sub,pre,over,under,kw in specs:
    for g,lom in blob_configs():
        seed+=1; m=blob_mask(g,lom)
        sv(blend(over,under,m,seed,**kw) if m.any() else under.copy(),sub,blob_name(pre,g,lom))
sv(cliff_side(7),'Vach','Vach_TrenCo')
lo=cliff_side(17); lo[:20]=cliff_side(27)[40:60]; sv(lo,'Vach','Vach_Duoi')
sv(sandstone_side(51),'Vach','Vach_DaCat')
json.dump(T,open('/home/claude/terrain/out4/tex_index.json','w'),ensure_ascii=False,indent=0)
cols=set()
for f in glob.glob(OUT+'/**/*.png',recursive=True):
    a=np.array(Image.open(f).convert('RGB')).reshape(-1,3); cols|=set(map(tuple,np.unique(a,axis=0)))
print(len(T),'texture; số màu:',len(cols))
