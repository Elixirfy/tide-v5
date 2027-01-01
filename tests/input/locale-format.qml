import QtQuick
import Quickshell
import "config"
import "components/Calculator.js" as Calculator
ShellRoot {
    id: root
    property int failures: 0
    property int total: 0
    function check(label, condition): void {
        ++total; if(!condition) ++failures;
        console.log(condition?"PASS":"FAIL",label)
    }
    Timer { interval: 300; running: true; onTriggered: {
        const vi=Qt.locale().name.startsWith("vi_")
        const sample=new Date(2027,0,13,10,47)
        const sunday=new Date(2027,0,17,10,47)
        const date=I18n.date(sample,false), sundayDate=I18n.date(sunday,false)
        root.check("Date order and weekday: " + date, date === (vi ? "Thứ Tư, 13/1/27" : "Wednesday, 1/13/27"))
        root.check("Sunday date: " + sundayDate, sundayDate === (vi ? "Chủ Nhật, 17/1/27" : "Sunday, 1/17/27"))
        root.check("24h Tide clock",I18n.clock(sample) === "10:47")
        root.check("First day of week",I18n.firstDayOfWeek === (vi ? 1 : 0))
        const input=vi?"1,5+2,25":"1.5+2.25"
        const normalized=I18n.calculatorExpression(input)
        root.check("Localized decimal input normalizes",normalized === "1.5+2.25")
        const result=Calculator.calculate(normalized)
        root.check("Locale decimal result",result.ok && I18n.calculatorResult(result.value) === (vi?"3,75":"3.75"))
        const bad=Calculator.calculate("1/0")
        root.check("Localized calculator error",!bad.ok && I18n.tr(bad.error) === (vi?"Không thể chia cho 0":"Division by zero"))
        console.log("LOCALE_FORMAT_TESTS:",root.total-root.failures,"/",root.total,Qt.locale().name)
        Qt.exit(root.failures?1:0)
    } }
}
