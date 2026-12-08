import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A low-cost, open line field, never a solid object. Idle motion is decorative.
/// Voice surfaces pass real audio amplitude; no synthetic activity indication.
class BacyPresence extends StatefulWidget {
  const BacyPresence({super.key,this.animate=true,this.energy=0,this.active=false});
  final bool animate,active;
  final double energy;
  @override
  State<BacyPresence> createState()=>_BacyPresenceState();
}
class _BacyPresenceState extends State<BacyPresence> with SingleTickerProviderStateMixin {
  late final _motion=AnimationController(vsync:this,duration:const Duration(seconds:9));
  @override
  void didChangeDependencies(){super.didChangeDependencies();_configure();}
  @override
  void didUpdateWidget(covariant BacyPresence oldWidget){super.didUpdateWidget(oldWidget);_configure();}
  void _configure(){
    if(widget.animate&&!MediaQuery.disableAnimationsOf(context)){
      if(!_motion.isAnimating)_motion.repeat();
    }else{_motion.stop();}
  }
  @override
  void dispose(){_motion.dispose();super.dispose();}
  @override
  Widget build(BuildContext context){
    final scheme=Theme.of(context).colorScheme;
    return Semantics(label:widget.active?'Voice activity':'Ambient line visualisation',image:true,
      child:RepaintBoundary(child:AnimatedBuilder(animation:_motion,builder:(_,__)=>CustomPaint(
        painter:BacyPresencePainter(phase:_motion.value,energy:widget.energy,accent:scheme.primary,
          dark:scheme.brightness==Brightness.dark),child:const SizedBox.expand()))));
  }
}
class BacyPresencePainter extends CustomPainter {
  const BacyPresencePainter({required this.phase,required this.energy,required this.accent,required this.dark});
  final double phase,energy;
  final Color accent;
  final bool dark;
  @override
  void paint(Canvas canvas,Size size){
    if(size.isEmpty)return;
    final w=size.width,h=size.height;
    final t=phase*math.pi*2;
    final response=energy.isFinite?energy.clamp(0.0,1.8).toDouble():0.0;
    final ink=Color.lerp(dark?const Color(0xFFC6CDCF):const Color(0xFF536061),accent,.30)!;
    final extent=math.min(h*.19,w*.11);
    final rect=Rect.fromLTWH(w*.06,0,w*.88,h);
    final shader=LinearGradient(colors:[ink.withValues(alpha:0),ink.withValues(alpha:.85),
      ink.withValues(alpha:.85),ink.withValues(alpha:0)],stops:const [0,.22,.78,1]).createShader(rect);
    for(int lane=0;lane<21;lane++){
      final depth=(lane-10)/10;
      final path=Path();
      for(int point=0;point<=96;point++){
        final u=point/96;
        final x=w*(.06+.88*u);
        final envelope=math.pow(math.sin(math.pi*u),1.7).toDouble();
        final drift=math.sin(u*math.pi*3.2+t+depth*.65);
        final ripple=math.sin(u*math.pi*7-t*2+depth*1.9);
        final y=h*.50+envelope*(depth*extent*.78+
          drift*extent*(.34+response*.90)+ripple*extent*(.07+response*.19))*
          (1-.17*depth);
        if(point==0){path.moveTo(x,y);}else{path.lineTo(x,y);}
      }
      canvas.drawPath(path,Paint()..style=PaintingStyle.stroke..strokeCap=StrokeCap.round
        ..strokeWidth=lane==10?1.4:.78..shader=shader);
    }
  }
  @override
  bool shouldRepaint(covariant BacyPresencePainter old)=>old.phase!=phase||old.energy!=energy||
    old.accent!=accent||old.dark!=dark;
}
