from pathlib import Path
import re
from html import escape
from reportlab.pdfgen import canvas
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'output/pdf/SE380-Trackr-Teknik-Rapor-ve-Sunum-Rehberi.pdf'
OUT.parent.mkdir(parents=True, exist_ok=True)
for name, file in [('TimesTR','times.ttf'),('TimesTR-Bold','timesbd.ttf'),('TimesTR-Italic','timesi.ttf')]:
    pdfmetrics.registerFont(TTFont(name, 'C:/Windows/Fonts/' + file))
pdfmetrics.registerFontFamily('TimesTR', normal='TimesTR', bold='TimesTR-Bold', italic='TimesTR-Italic', boldItalic='TimesTR-Bold')
styles = {
 'body': ParagraphStyle('body',fontName='TimesTR',fontSize=11.5,leading=15.5,spaceAfter=8,splitLongWords=True),
 'title': ParagraphStyle('title',fontName='TimesTR-Bold',fontSize=23,leading=27,spaceAfter=16),
 'h2': ParagraphStyle('h2',fontName='TimesTR-Bold',fontSize=15,leading=19,spaceBefore=15,spaceAfter=9,keepWithNext=True),
 'h3': ParagraphStyle('h3',fontName='TimesTR-Bold',fontSize=12,leading=16,spaceBefore=8,spaceAfter=5,keepWithNext=True),
 'bullet': ParagraphStyle('bullet',fontName='TimesTR',fontSize=11.5,leading=15.5,leftIndent=13,firstLineIndent=-10,spaceAfter=5),
}
def fmt(s):
    s=escape(s)
    s=re.sub(r'\*\*(.+?)\*\*',r'<b>\1</b>',s)
    s=re.sub(r'https://[^\s]+',lambda m:'<link href="'+m[0]+'" color="#17515a">'+m[0]+'</link>',s)
    return s
story=[]
for block in (ROOT/'docs/SE380-teknik-rapor-ve-sunum.md').read_text(encoding='utf-8').split('\n\n'):
    block=block.strip()
    if not block: continue
    if block.startswith('# '): style='title'; value=block[2:]
    elif block.startswith('## '): style='h2'; value=block[3:]
    elif block.startswith('### '): style='h3'; value=block[4:]
    else:
        lines=block.splitlines()
        if all(re.match(r'^(- |\d+\. )',x) for x in lines):
            for line in lines:
                story.append(Paragraph(fmt(line.replace('- ','• ',1) if line.startswith('- ') else line),styles['bullet']))
            continue
        style='body'; value=' '.join(lines)
    story.append(Paragraph(fmt(value),styles[style]))

class NumberedCanvas(canvas.Canvas):
    def __init__(self,*a,**kw):
        super().__init__(*a,**kw); self.states=[]
    def showPage(self):
        self.states.append(dict(self.__dict__)); self._startPage()
    def save(self):
        total=len(self.states)
        for state in self.states:
            self.__dict__.update(state)
            self.setStrokeColor(colors.HexColor('#b8c2c5'));self.setLineWidth(.4)
            self.line(54,45,A4[0]-54,45)
            self.setFillColor(colors.HexColor('#465255'));self.setFont('TimesTR',9)
            self.drawString(54,31,'SE380 Trackr | Teknik rapor ve sunum rehberi | 13.12.2026')
            self.drawRightString(A4[0]-54,31,f'{self._pageNumber} / {total}')
            super().showPage()
        super().save()
doc=SimpleDocTemplate(str(OUT),pagesize=A4,rightMargin=54,leftMargin=54,topMargin=48,bottomMargin=60,title='SE380 Trackr - Teknik Rapor ve Sunum Rehberi',author='SE380 Trackr - Yapay zekâ destekli çalışma raporu')
doc.build(story,canvasmaker=NumberedCanvas)
print(OUT)
