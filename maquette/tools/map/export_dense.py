from pathlib import Path
import xml.etree.ElementTree as ET
import json,struct,base64
colors,parts=json.loads(Path('tools/map/nexus_blockout.luau').read_text(encoding='utf8').split('[=[')[1].split(']=]')[0])
r=ET.Element('roblox',version='4')
def prop(p,t,k,v):
    ET.SubElement(p,t,name=k).text=str(v)
def item(parent,t,name):
    n=ET.SubElement(parent,'Item',{'class':t,'referent':'RBX'+format(len(list(r.iter('Item'))),'032X')})
    p=ET.SubElement(n,'Properties')
    prop(p,'string','Name',name)
    return n,p
def attr(p,name,v):
    prop(p,'BinaryString','AttributesSerialize',base64.b64encode(struct.pack('<II',1,len(name))+name.encode()+v).decode())
w,_=item(r,'Workspace','Workspace')
m,p=item(w,'Model','NexusBlockout')
attr(p,'RiftbornLayoutV2',bytes([3,1]))
folders={}
for k,x,z,X,Z,h,y,name,face in parts:
    if k not in folders: folders[k]=item(m,'Folder',k)[0]
    _,p=item(folders[k],'SpawnLocation' if k=='Spawn' else 'Part',name)
    for t,b in [('Anchored',True),('CanTouch',k=='Spawn'),('CanCollide',k not in ['Passage','Marque'])]:
        prop(p,'bool',t,str(b).lower())
    prop(p,'Color3uint8','Color3uint8',int('ff'+colors[k],16))
    for key in ['TopSurface','BottomSurface']: prop(p,'token',key,0)
    prop(p,'token','Material',272)
    if face: attr(p,'Facade',bytes([2,1,0,0,0])+face.encode())
    for tag,key,vals in [('CoordinateFrame','CFrame',[(x+X)/2,y+h/2,(z+Z)/2,1,0,0,0,1,0,0,0,1]),('Vector3','size',[X-x,h,Z-z])]:
        a=ET.SubElement(p,tag,name=key)
        for t,v in zip(['X','Y','Z']+['R%d%d'%(i,j) for i in range(3) for j in range(3)],vals):
            ET.SubElement(a,t).text=str(round(v,5))
ET.ElementTree(r).write('NexusDense.rbxlx',encoding='utf8')
print(len(ET.parse('NexusDense.rbxlx').findall('.//Item[@class="Part"]')))
