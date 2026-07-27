import com.sun.org.apache.bcel.internal.classfile.*;
import com.sun.org.apache.bcel.internal.generic.*;
import java.io.*;
import java.util.*;

/** Replace named methods in a .class file with empty (return-only) bodies. */
public class NoOpMethods {
    public static void main(String[] args) throws Exception {
        String classFile = args[0];
        Set<String> targets = new HashSet<>(Arrays.asList(args).subList(1, args.length));
        JavaClass jc;
        try (InputStream in = new FileInputStream(classFile)) {
            jc = new ClassParser(in, classFile).parse();
        }
        ClassGen cg = new ClassGen(jc);
        ConstantPoolGen cp = cg.getConstantPool();
        int patched = 0;
        for (Method m : cg.getMethods()) {
            if (!targets.contains(m.getName()) || m.isAbstract() || m.isNative()) continue;
            if (m.getReturnType() != Type.VOID)
                throw new IllegalStateException("only void methods supported: " + m);
            MethodGen mg = new MethodGen(m, cg.getClassName(), cp);
            InstructionList il = new InstructionList();
            il.append(InstructionFactory.createReturn(Type.VOID));
            mg.setInstructionList(il);
            mg.removeExceptionHandlers();
            mg.removeLineNumbers();
            mg.removeLocalVariables();
            mg.removeCodeAttributes();
            mg.setMaxStack();
            mg.setMaxLocals();
            cg.replaceMethod(m, mg.getMethod());
            il.dispose();
            patched++;
            System.out.println("no-op'd " + cg.getClassName() + "." + m.getName() + m.getSignature());
        }
        if (patched == 0) throw new IllegalStateException("no target methods found: " + targets);
        cg.getJavaClass().dump(classFile);
    }
}
